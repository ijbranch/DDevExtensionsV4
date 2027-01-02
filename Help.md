# DDevExtensions Help

Developer reference for version 4: architecture, settings, defaults and how each feature works inside.

**Using DDevExtensions?  Read [Users Guide.md](Users%20Guide.md)**: where each feature is, its options, and what to do when something looks wrong.  `Help/User Guide.chm` is the same guide as a Windows help file: after editing the guide, rebuild it with `python Help/genhelp.py` ( needs pandoc and Microsoft HTML Help Workshop ).  A picture in the guide goes in `Help/Images/`, written with a path relative to the guide ( `![Visual Forms](Help/Images/visual-forms.png)` ): the builder packs it into the `.chm` and fails on a missing one.  A change to a window, menu, toolbar or options page that the guide shows gets its new picture in the same change.

---

## Table of Contents

1. [Quick Reference](#quick-reference)
2. [Getting Started](#getting-started)
3. [Switching Features Off and Other Notes](#switching-features-off-and-other-notes)
4. [Feature Reference (A-Z)](#feature-reference-a-z)

---

## Quick Reference

| Feature | Default | Access Method |
|---------|---------|---------------|
| Action Hints | ON | Automatic ( rest the mouse on a toolbar button ) |
| Activate Project | ON ( Switch Project Ctrl+Alt+Shift+D / Ctrl+Alt+Shift+B ) | Project > Activate Project; shortcuts on the Key Bindings page |
| Auto-save After Compile | OFF | Options |
| Export Options | ON | Options page ( Export... / Import... ) |
| Bookmark Guide | ON | Automatic ( arrows in its own gutter column; rest the mouse on one ) |
| Build Statistics | ON | Tools menu (when enabled) |
| Code Quality Analyser | ON | Tools > DDevExtensions > Code Analysis |
| Code Style Checker | ON | Tools > DDevExtensions > Code Analysis |
| Code Template Wizard | ON | File > New > Other > Code Template Wizard; Edit > Edit Code Template; Tools > DDevExtensions > Files > New Code Template |
| Compile Backup | ON | Automatic |
| Compile Progress | ON | Automatic |
| Compile Style Check | OFF | Options (auto after compile) |
| Component Selector | OFF | Its toolbar; configurable hotkey |
| Confirm Ctrl+F1 While Debugging | ON | Automatic |
| Console | ON ( cmd ) | View > Tool Windows > Console; Run > Run in Console; Tools > DDevExtensions > Shell |
| Dead Code Detector | ON | Tools > DDevExtensions > Code Analysis |
| Debug Visualizer Wizard | ON | File > New > Other > Debug Visualizer; Tools > DDevExtensions > Debugger |
| Decirculariser | ON | Tools > DDevExtensions > Units |
| DFM Link Guard | ON | Automatic (Messages pane, on each form save) |
| DFM/PAS Consistency Checker | ON | Tools > DDevExtensions > Code Analysis |
| Dependency Viewer | ON | Tools > DDevExtensions > Units |
| Disable Source Formatter Hotkey | OFF | Options |
| Don't Break on Spawned Processes | OFF | Options |
| Editor Tab Double-Click | Zoom | Double-click tab |
| Empty Event Handler Detector | ON | Tools > DDevExtensions > Code Analysis |
| Enhanced Key Bindings | ON | Automatic |
| External Mod Monitor | ON | Options (automatic monitoring) |
| File Actions | ON | Project Manager right-click; editor tab right-click; File Actions menu ( after Component ); Tools > DDevExtensions > Files > File Actions |
| File Cleaner | ON | Automatic |
| Find Unit Replacement | ON | File > Use Unit; Search > Find Unit-File... |
| Form Mouse Scroll | ON | Automatic (Options to turn off) |
| Force Close the IDE | ON ( 32-bit IDE only ) | Hold Ctrl while closing the IDE ( kills it: desktop and options are not saved ) |
| IDE Path Sorter | ON | Tools menu (below Build Tools...) |
| Sort Projects in Group | ON | Tools menu (below IDE Path Sorter) |
| IDE Path Compactor | ON | Tools menu (below IDE Path Sorter and Sort Projects in Group) |
| Method Separators | ON | Automatic (Options to configure) |
| Parallel Build All | ON | Project > Build All Projects (Options to configure).  **Tested on Delphi 13 only** |
| Release Compiler Cache | OFF | Options |
| Remove Explicit* Properties | OFF | Options |
| Remove TextHeight Property | OFF | Options |
| Replace Open File At Cursor | OFF | Options |
| Section Toggle (Interface/Implementation) | OFF | Keys chosen on the Key Bindings page |
| Show All Inheritable Modules | OFF | Options |
| Show Project for Active File | ON | Automatic |
| Smart Desktop | ON ( nothing chosen, so nothing changes until a desktop is chosen ) | Options page; at start-up |
| Structure View Collapse | ON ( no shortcut until one is set; auto-collapse OFF ) | Shortcut set on the Key Bindings page |
| Switch Project for File | ON | Automatic |
| TLabel.Margins.Bottom to Zero | ON | Automatic |
| TODO/FIXME Aggregator | ON | Tools > DDevExtensions > Code Analysis |
| Unreachable Code Detector | ON | Tools > DDevExtensions > Code Analysis |
| Unused Unit Detector | ON | Tools > DDevExtensions > Code Analysis |
| User Guide | Always | Tools > DDevExtensions; F1 in our windows and options pages |
| Copy Diagnostic Report | Always | Tools > DDevExtensions |
| Uses Clause Manager | ON | Tools > DDevExtensions > Units |
| Visual Forms | ON | View > Visual Forms; Tools > DDevExtensions > Units; Ctrl+Shift+F12 ( Key Bindings page ); Options > Forms > Visual Forms; designer verb Capture Form |
| Watch Property Groups | ON ( no shortcut until one is set ) | View > Debug Windows; Tools > DDevExtensions > Debugger; shortcut on the Key Bindings page |
| Disable Alpha-sort Class Completion | OFF ( 32-bit IDE only ) | Options |
| Focus Editor | ON ( 32-bit IDE only, no option ) | Automatic |
| Reload Changed Files | ON ( 32-bit IDE only, no option ) | Automatic |
| Search Bar at the Top | OFF | Options ( Extended IDE Settings ); after an IDE restart |
| Delete Global Atoms of Killed Programs | ON | Automatic; switch in Options ( Extended IDE Settings ) |
| Set Versioninfo | ON ( no option ) | Project > Set Versioninfo... |
| Start Parameters | ON, toolbar hidden | The Start Parameters toolbar |
| Tab in the Code Insight List | ON ( 32-bit IDE only, no option ) | Automatic |
| Window Size Guides | ON | Automatic ( in the form designer; Options to configure ) |

---

## Getting Started

### Version and release stage

The numbers from 4.0.0.0 to 4.28.16 in this file ( "since 4.18.11", "4.4.7 Beta" ) are those of the development builds and betas that led to the release 4.0.0, which holds them all: a higher number there is an older build.  The releases after it count on from 4.0.0: 4.1.2 ( 2026-12-30 ) is the second, 4.1.3 ( 2026-12-31 ) the third, 4.1.4 ( the same day ) the fourth, 4.1.5 ( 2027-01-01 ) the fifth, 4.1.6 ( 2027-01-02 ) the sixth, and 4.0.1 and 4.1.1 to 4.1.5 in this file mean what it brought, not the development builds with those numbers.

- What each number means, and that the fix number is never reset, is under "Version numbers" in `README.md`.
- `Source/version.inc` holds `VersionNumber` ( major.feature.fix ) and `VersionStage` ( the word shown after the number, such as `Beta`; empty for a release ).  Both `.dproj` files carry the same number in every configuration and count the builds; a test compares them ( `TestPluginVersionDUnitX` ).
- `AppConsts.sPluginVersion` reads all four numbers from the version resource of the running file and adds the stage when there is one, so the splash screen, the IDE's About box ( `sPluginName` ) and the version label name the build that is loaded, such as `4.1.4.21`.  Below the version, our About dialog and the IDE's own Help > About entry show one text, `AppConsts.sPluginAboutText`: authors, credits, licence and source address.  The two DLLs count their builds apart.  A settings export records `VersionNumber` alone.
- The installer's file and registry steps are in `Installer/InstallSteps.pas`, free of its form and tested by `TestInstallStepsDUnitX` ( 4.4.14 ): a file is copied beside its target and then moved over it, and a registry entry that cannot be removed stops the uninstall before the DLL is deleted.  The interceptor is copied before the plug-in.  A `.map` is copied only when its time is within five minutes of its DLL's ( `MapBelongsToPlugin` ), else an installed one is deleted.  An IDE that has the expert registered, or the plug-in's files still in the install folder ( an uninstall that met a loaded DLL ), but cannot be installed in from here is listed for uninstalling only.  The reason is shown below the list for that one and for an IDE not listed ( `NotInstallableText` ), after the advice to extract the whole zip when a plug-in is not beside the installer.
- The installer's icon is `Installer/InstallDDevExtensions_Icon.ico`, named by `Icon_MainIcon` in its `.dproj`.  Its `.res` is not in git: the IDE and MSBuild make it, icon and version included, from the `.dproj`, so in a clean clone build it that way first; `dcc32` alone finds no `.res`.
- A Debug build of the plug-in checks ranges and integer overflow ( `DelphiExtension.inc`, and the Debug settings of the `.dproj` ); a Release build does not.  Code that counts on wrap-around switches the check off for itself and says why, as `Hooking.pas` does.
- A build with a stage also carries the Windows pre-release flag: `VerInfo_PreRelease` in the Base group of both `.dproj` files, taken out for a release.  `ProductVersion` stays the plain number: the pre-commit hook keeps it equal to `FileVersion`.
- `Help/genhelp.py` reads `version.inc` and titles the help file with it, so a new number means a new help file.

### 64-bit IDE Host Notice (Delphi 13)

DDevExtensions v3.16.5 added support for the Delphi 13.1 64-bit RAD Studio personality (`bin64\bds.exe`), which is where it was built and tested.  V4 supports Delphi 13 and later only, so `DDevExtensionsD130x64.dll` is the only 64-bit build ( the Delphi 12.2 preview build was dropped on 2026-12-13 ).

The 32-bit IDE host (`bin\bds.exe`) is unchanged and remains the primary target with the full feature set.

**Features inactive on the 64-bit IDE host** (rely on x86 inline asm or 5-byte JMP-rel32 hooks that don't port to Win64):

- Compile Progress hook
- Document Module handler, and with it Reload Changed Files
- Focus Editor ( `HookFunction` installs nothing there )
- Disable Alphasort Class Completion
- Show File Project In Project Manager
- Compile Progress: the progress bar in the IDE's compile window ( it needs the `TProgressForm` hooks ) and Release compiler unit cache.  Build Statistics, the style check after compile and Auto-save run on the 64-bit IDE ( the statistics since 2026-12-22, see the Compile Interceptor below )
- Tab closing the Code Insight list (`CodeInsightHandling`)
- Chain-back callers of `RedirectOrgCall` / `CodeRedirect` — hooks whose replacement calls the original function still need a trampoline that does not port to Win64, so they remain inactive.

**Shown as unavailable since 3.24.16.**  Options that cannot work on the 64-bit IDE are disabled there, with the hint "Not available on the 64-bit IDE", rather than left to look as if they work.  Their settings are kept for the 32-bit IDE, which shares the configuration file:

- **Compilation page** (Options > DDevExtensions > Build > Compilation): only the two Release compiler unit cache options.  Build Statistics and Run style check after compile work there since 2026-12-22, Auto-save after compile since 2026-12-13.
- **Projects page** (Options > DDevExtensions > Build > Projects): Switch project for file and Show project for active file.
- **Extended IDE Settings (DSU) hooks**: Editor tab double-click action, Replace Open File At Cursor, Don't break on spawned processes, Confirm Ctrl+F1 while debugging and Disable alpha-sort class completion.

> **Restored on Win64 on 2026-12-13: the IDE compile and file notifier.**  From May to December 2026 it was not registered on the 64-bit IDE, because registering it made the IDE fault in `rtl370.bpl` during "Checking project dependencies...".  A live test on 2026-12-13 no longer reproduced that, so it is registered on both IDEs again.  That brings back, on the 64-bit IDE, External Mod Monitor's compile tracking ( files changed during a compile are held back until it ends ) and its prompt pick-up of newly opened projects, and save tracking of modules opened after start-up ( File Cleaner cleans after saving them ).  Compile Backup runs on the 64-bit IDE as well since the same day.

> **Restored on Win64 in v3.20.9:** the Form Designer DFM-property cleaners — *Remove Explicit\** and *Remove TextHeight* ( and *Remove PixelsPerInch*, removed in 4.7.24 ) — formerly fell under the `CodeRedirect` restriction above and were greyed out on the 64-bit host. They are *full-replacement* hooks (their replacement `DefineProperties` never calls the original), so they now install through an x64-safe primitive (`InstallFullReplaceHook`, a 14-byte absolute indirect jump) and are fully functional on the 64-bit IDE. The global `CodeRedirect` is unchanged, so the genuine chain-back hooks listed above stay inactive.

All other features — Dependency Viewer, Code Quality Analyser, Unused Unit Detector, Dead Code Detector, Unreachable Code Detector, Empty Event Handler Detector, Uses Clause Manager, Decirculariser, DFM/PAS Consistency Checker, Code Style Checker, TODO/FIXME Aggregator, IDE Path Sorter, IDE Path Compactor, Sort Projects in Group, External Mod Monitor, Method Separators, Build Statistics, etc. — run on the 64-bit host.

**Win64 shutdown diagnostic log.** If anything in the plug-in raises an exception while the 64-bit IDE is shutting down, a single attributed line is appended to:

```
%APPDATA%\DDevExtensions\Win64Shutdown.log
```

A clean shutdown leaves the file unchanged. Once it reaches 256 KB it becomes `Win64Shutdown.old.log`, in place of the one before, and a new one is begun. If you ever see new lines appear after exiting the 64-bit IDE, send the line — it identifies the exact step that faulted (e.g. `step TCompileProgress.FormNativeProgress.Free threw EAccessViolation: ...`). Live capture is also possible by running [DebugView](https://learn.microsoft.com/en-us/sysinternals/downloads/debugview) or [DebugView++](https://github.com/CobaltFusion/DebugViewPP) elevated with Capture Win32 + Capture Global Win32 enabled. The 32-bit IDE does not produce this log.

### Accessing DDevExtensions Options

Every DDevExtensions page is in the IDE's own Options dialog, under **Third Party** > **DDevExtensions**, one page per feature ( since V4; DDevExtensions' own Options dialog is retired ).

1. Go to **Tools** > **DDevExtensions** > **Options...**, which opens the IDE's Options dialog at the DDevExtensions page you last closed it on ( remembered across restarts; Build > Compilation the first time ), or to **Tools** > **Options...** and then **Third Party** > **DDevExtensions** in the tree.
2. Open the feature's group, then its page.  Since 4.16.6 the pages sit in six groups: **Code Analysis**, **Editor**, **Forms**, **Build**, **Files** and **IDE**.  A location written below as "Options > DDevExtensions > Group > X" is page X in that group.
3. **Save** saves every DDevExtensions page that was opened; **Cancel** saves none.

For a developer: a feature hands over its page as before ( `TPluginConfig.GetOptionPages` returns a `TTreePage` whose frame implements `ITreePageComponent` ).  `DDevExtOptionsPages` adds it to the IDE through `INTAAddInOptions`; `TreePageOptionsSlot` calls the frame's `SetUserData`, `LoadData` and `Selected` when the IDE creates it, and `Unselected` and `SaveData` when the dialog is accepted.  A page whose `LoadData` raised is never saved.  The pages come out of the IDE as their features are destroyed, and any left over in the `OptionsPages` shutdown step.  **A new page must be added to a group** in `OptionsPageGroups.cPageGroups`: the IDE files it as `DDevExtensions.<group>.<page>`, and a page the table does not name raises when it registers.  Open a page from code with `ShowOptionPage( <page caption> )`, never by building the caption.

### DDevExtensions Menu Structure

All DDevExtensions tools are organized under a single submenu, in five groups ( since 2026-12-14; Shell 4.12.5 ), then Options, User Guide, Copy Diagnostic Report and About.  This is the order the code creates: `Main.IDELoaded` adds a separator, Options..., User Guide, Copy Diagnostic Report and About..., then runs the late loaders in the order `RegisterPlugins.pas` registers them; each tool adds its item to its group through `Main.DDevExtensionsMenuGroup`.  A group is made above the separator when its first item arrives, always in the order Code Analysis, Units, Files, Debugger, Shell whatever order the tools load in ( `MenuGroups.pas` ), and goes again when its last item goes ( a tool switched off, or named in `DisabledFeatures` ), so an empty group never shows; with no group at all the separator is hidden too.  Within a group the items keep the load order.  The Options pages have six groups of their own ( see above ), which do not match the menu's.

```
Tools
  ├── DDevExtensions                    (inserted after Debugger Options...; else before the Tools item; else second)
  │     ├── Code Analysis
  │     │     ├── Code Quality Analyser...
  │     │     ├── Unused Unit Detector...
  │     │     ├── Dead Code Detector...
  │     │     ├── Unreachable Code Detector...
  │     │     ├── Empty Event Handler Detector...
  │     │     ├── DFM/PAS Consistency...
  │     │     ├── Code Style Checker...
  │     │     └── TODO/FIXME Aggregator...
  │     ├── Units
  │     │     ├── Dependency Viewer...
  │     │     ├── Uses Clause Manager...
  │     │     ├── Decirculariser...
  │     │     └── Visual Forms  ( new in 4.19.14 )
  │     ├── Files
  │     │     ├── File Actions        ( submenu: the commands on the editor's file, then File Actions Options... )
  │     │     └── New Code Template...  ( the Code Template Wizard, new in 4.9.4 )
  │     ├── Debugger
  │     │     ├── Watch Property Groups  ( new in 4.10.4 )
  │     │     └── New Debug Visualizer...  ( the Debug Visualizer Wizard, new in 4.11.5 )
  │     ├── Shell
  │     │     ├── Console  ( new in 4.12.5 )
  │     │     └── Run in Console  ( new in 4.12.5 )
  │     ├── ─────────────
  │     ├── Options...
  │     ├── User Guide              ( new in 4.1.3 Beta )
  │     ├── Copy Diagnostic Report  ( new in 4.1.1 )
  │     └── About...
  │
  ├── (first Tools item whose caption contains "Build")
  ├── IDE Path Sorter...                (IDE path management - separate from DDevExtensions submenu)
  ├── Sort Projects in Group...         (Alphabetise the open project group's members)
  ├── IDE Path Compactor...             (Shorten the IDE library path strings)
  │
  └── Build Statistics...               (appended to the end of the Tools menu; shown only when enabled)
```

The three Tools-menu commands are placed by caption, in registration order: IDE Path Sorter goes directly below the first item whose caption contains "Build", IDE Path Compactor directly below IDE Path Sorter, and Sort Projects in Group (registered last) also directly below IDE Path Sorter, which puts it between the Sorter and the Compactor; it falls back to the first "Build" item only when IDE Path Sorter is disabled.  If the only "Build" item is Build Statistics, all three follow it at the end of the menu.

![The Tools menu with DDevExtensions and its Code Analysis submenu open](Help/Images/ddevextensions-menu.png)

### Developer Tools ( not part of the DLL )

The `Tools` folder holds programs that are run by hand; the IDE and the DLL never call them.  One script there, `Set-OlderIdeImports.ps1`, runs in every build.

| Tool | What it is for | When to run it |
|------|----------------|----------------|
| `Tools\CheckIdeImports` | `Check-IdeImports.py` checks every import the two `Bin` DLLs take from the IDE's own packages against the installed IDE's exports ( `bin` for the 32-bit DLL, `bin64` for the 64-bit one ), and every mangled name a DLL looks up at run time ( `GetProcAddress` ), which a missing one makes a warning.  It reads the import tables itself: `pefile` leaves out names with a `%` without a word.  Exit 1: a 32-bit import is missing, so the 32-bit IDE will not load DDevExtensions at all; a missing `delayed` import would be only a warning, because it fails when first called ( the 64-bit DLL has had none from an IDE package since 4.1.6: what only the 32-bit IDE exports is compiled for Win32 alone, and the 64-bit names are looked up ).  Exit 1 too when a DLL starts a `designide` unit that Delphi 13.0 is not known to have: it would load here, not in an older Delphi 13.  Add such a unit to `Set-OlderIdeImports.ps1`, which the PostBuildEvent of `DDevExtensions.dproj` runs after every link: it points the unit's start-up and shut-down imports at those of `ToolsAPI`, since in a package each only counts its users | After every RAD Studio update, patch or repair, after adding an IDE import, and on the built DLLs before every release: no build runs it.  Usage: `python -I Tools\CheckIdeImports\Check-IdeImports.py` |
| `Tools\DfmNoiseMeasure` | Console tool: `identity` proves the DFM parser gives back every `.dfm` under a folder byte for byte; `compare` sorts the changes between saved versions of forms ( from git history, with `Export-DfmHistory.py` ) into IDE noise, lost links and real edits; `links` checks every link between modules has a target and that no link a past save lost is still lost ( one command: `Check-DfmLinks.ps1 -Root <folder>` ) | To check the links between modules ( worth a run now and then, and after any mass edit of forms ); after changing `gllDelphiDFMParser` or `gllDfmCompare` ( run `identity` over a few real projects ), or to re-measure before changing the DFM cleaners or the DFM Link Guard.  Usage: its `Help.md` |
| `Tools\LinkMapFile` | JVCL's `linkmapfile.exe` ( not in the repository ), which embeds the map file in the DLL for upstream's debug info | Run by `build.bat` when the exe is present; a build in the IDE does not use it |

### Configuration Files

DDevExtensions stores settings in:
```
%APPDATA%\DDevExtensions\
```

The features' settings share one XML file per IDE version, `DDevExtensions<n>.xml` (for example `DDevExtensions37.xml` for Delphi 13), with one node per feature (`KeyBindings`, `CompileProgress`, ...).  The per-feature files of builds older than that shared file (e.g. `KeyBindings37.xml`) are no longer read ( since 4.18.11 ).  Other files kept there: `LibraryPathBackups<n>.v2.xml` (the IDE Path Sorter and Path Compactor backup history; `LibraryPathBackups<n>.profile-<name>.v2.xml` for an IDE started with `-r<name>`), `LayerConfig.txt` (the Dependency Viewer's layers) and `Win64Shutdown.log`.

Since 3.24.16 the settings file is saved by writing a uniquely named temporary file and replacing the original, so a crash cannot truncate it and the 32-bit and 64-bit IDEs cannot collide.  On load it gets brief retries (the other IDE may be saving it).  A file that opens but will not parse is moved aside as `<file>.corrupt-<yyyymmdd-hhnnss>` with one warning, and the defaults are used; a file that cannot be opened at all is left untouched and saving is blocked for the session, so your settings are never overwritten with defaults.  Only a parse error ( `EDOMParseError` ) or a missing root element counts as damage; any other failure while loading ( `sloFailed`: a fault of ours, memory, COM ) is shown with its class name and treated like a file that could not be opened.  Since 3.26.23 a save writes only the feature nodes this IDE changed since its last save and takes every other node from the file as it is on disk ( read under a named mutex, so the two IDEs save one at a time ): with both IDEs open, a change made in one is no longer reverted by the next save in the other.  A feature node counts as changed only when its content differs from what this IDE last loaded or saved, so pressing Save in the Options dialog does not push back a page you only looked at.  Inside one feature the merge is per setting ( since 4.18.11 ): what this IDE changed is written, the rest comes from the disk.  A setting the file did not hold when this IDE started counts as changed only when it differs from its value at start-up ( `TConfiguration.RecordStart`, which keeps the feature's published properties as they were once loaded ).  Settings and attributes a build does not know, such as a newer build's, are kept when it saves the feature ( since 4.18.11; `TConfiguration.Store` ).  A feature that holds a list is still written whole, and an IDE running a build older than 3.26.23 still saves all its settings unmerged.  A save never writes over a copy on disk it has not been able to merge: another IDE's changes would go without a word.  While the file is held by another program the save tries again for half a second, as the load does, then fails; it also fails when the mutex is not free within 5 seconds, or cannot be opened.  After a failed save the changes stay marked, the next save writes them, and `EndUpdateReportingFailure` gives the reason.  A file that has become damaged since it was loaded ( it does not parse ) is moved aside as `<file>.corrupt-<yyyymmdd-hhnnss>`, this IDE's settings are written whole in its place, and the user is told where the old file is; when that write fails, the message says that there is no settings file now ( `SaveLocked` ).  A file that declares another encoding is not damaged: it is merged, and saved as UTF-8.  The document texts a save compares and merges are made in memory ( `IXmlDocument.SaveToStream`, the same bytes as `SaveToFile` ); only the file itself is written through a temporary file and flushed to disk.  The file is read strictly since 4.17.8 ( `Source/Shared/TextDecoding.pas`, `DecodeUtf8Strict` ): before, a damaged byte was turned into U+FFFD and saved back.

One save in Tools > Options writes the file once, for all pages ( since 4.18.11 ); a failed save is shown once and tried again at the next change.  Messages about the file wait until the IDE is up ( `Source/StartupNotices.pas` ).  So does the one that names each feature that could not start ( `Source/FeatureLoaders.pas`, 4.4.12 ): the features after it start first.  The document is `Source/SettingsDocument.pas`, the merge `Source/PluginConfigCore.pas`.

---

## Switching Features Off and Other Notes

- All features can be disabled via environment variable: `DDevExtensions.DisabledFeatures` (semicolon-separated list).  Since 3.24.16 a name that matches no feature of any DDevExtensions version is logged and shown once per distinct set of names on the machine, with the section of the user guide that lists the names ( `CFeatureNamesSection`; a test checks the guide has it )
- Since 3.24.16 every project scan can be cancelled (a Cancel Scan button, or the scan button while it runs), stops when the IDE closes or the scanned project is no longer active, reads a unit that is open in the editor from its buffer (so unsaved edits count) and any other from disk, and never opens a module, so no form designer is loaded and no "Class not found" prompt can appear
- Each feature stores settings independently in `%APPDATA%\DDevExtensions\`
- No feature depends on another being enabled - use what works for your workflow

**Tools menu guard** ( 4.18.14, `Source/Shared/IDE/ToolsMenuGuard.pas`; no options page ): when the IDE has loaded, `coreide`'s `Transfer.LoadTransfer` frees every item below `ToolsToolsItem` in the Tools menu, then adds the user's tools.  LMD DialogPack ( `CADAddIn.pas`, 32-bit IDE only ) adds `JSConstructADialogItem` at the end of that menu and keeps the pointer.  `AddKeyboardBinding` makes the IDE call `BindKeyboard` of every partial binding again, and LMD's reads `FMenuItem.Name`: an access violation at `rtl370` + `$1320D` at start-up, and at + `$100EC` when LMD frees the item again at close.  The guard listens for `ofnPackageInstalled` and moves the item above the mark with `MoveItemAbove` ( `MenuGroups.pas` ).  It finds the item under the main form, because `AddActionMenu` takes it over from the main menu.  Check it by looking at the Tools menu: "Construct A Dialog" must be above Configure Tools; a start without an error proves nothing, as the freed memory often survives.

**Palette icon guard** ( 4.4.7 Beta, 64-bit IDE only, `Source/Shared/IDE/PaletteIconGuard.pas`; no options page ): `delphicoreide370`'s `Comppalmgr.TDrawImageInMainThread` loads the palette's icons on its own thread, despite its name, and looks for each one with `System.EnumModules` and `FindResource` through every loaded package.  At close the main form's destruction unloads the design packages ( `Pakmgr.TDesignPackages.Clear` ) with no lock between the two, so the IDE sometimes ended with an access violation in `ntdll!RtlImageNtHeaderEx` or `rtl370!EnumModules`.  The guard is a component owned by `Application`, newer than the main form, so it is destroyed first; it points `delphicoreide370`'s import of `EnumModules`, which only that icon search uses, at a `ret` in memory of its own that is never freed, then waits 50 ms for a search already under way.  The search finds nothing, which the IDE handles as for a component without an icon.  If a RAD Studio update renames the symbol, the guard does nothing and says so with `OutputDebugString`.  To check it, start the 64-bit IDE under `cdb` with a project, open a form in the designer, which makes the palette load its icons, and close the IDE about three seconds later: without the guard ( `DDevExtensions.DisabledFeatures=PaletteIconGuard` ) some of the closes give access violations with `Comppalmgr` in the stack ( 2026-12-23, six closes each, alternating: 3 with DDevExtensions and the guard off, 4 with DDevExtensions not loaded at all, none with the guard on ).  Reported to Embarcadero as RSS-6624 ( 2026-12-23 ): when a RAD Studio release fixes it, test without the guard and take it out.  In some closes the IDE unloads no package at all, and then the fault cannot occur: most likely those that begin before start-up has finished, because `TApplication.Run` is what registers the unloading ( `DoneApplication` ).  Arm the breakpoints only once the IDE is up: armed from the start, they were hit hundreds of times and changed how the IDE closed.

**User Guide menu item** ( 4.1.3 Beta, `Source/UserGuide.pas`; no options page ): opens `DDevExtensions-User-Guide.chm` ( `AppConsts.sUserGuideFile` ) beside the loaded DLL with `ShellExecute`; a missing file gets a message.  The installer copies it there when it is beside the installer, as in the public zip, and deletes the copy's `Zone.Identifier` stream, because the help viewer shows a marked `.chm` with empty pages.  It is copied last, so an open guide does not stop the plug-in's own files, and removed when no Delphi 13 IDE has the plug-in any more.  `Bin` has no guide in it, so an installer run from there leaves it out.

**Copy Diagnostic Report** ( 4.1.1, `Source/DiagnosticCommand.pas`; no options page ): collects the facts and puts the text on the clipboard.  `Source/DiagnosticReport.pas` writes the text and is RTL-only, so it is tested.  Facts: `sPluginVersion`; the file versions of `bds.exe` and of the package `BorlandIDEServices` lives in ( `designide` ), because an update can change one without the other; `TOSVersion`; the features named in `DDevExtensions.DisabledFeatures`, with unknown names only counted; the value names under the IDE's `Experts` or `Experts x64` key; every notice given since the start ( `UserNotices.Given`, features that could not start among them ); the last 10 lines of `Win64Shutdown.log`.  `WithoutPrivateText` then goes over the whole text: a path, relative ones included, is taken out up to the next character no path can hold ( so the error after `file.pas: ` stays ), and so are e-mail addresses and, where no letter stands beside them, the names of the user, the profile folder, the computer and its domain and any unknown feature names ( the start-up notice about those names them ).  Not in the report: what goes to the Messages tab or into a message box of its own.  A new fact needs no scrubbing of its own, but must not hold what those rules cannot recognise, such as a project's name.

**F1 opens the guide at the right page** ( 4.2.3 Beta, `Source/GuideForms.pas`, `Source/UserGuideTopics.pas`; no options page ): every form of ours descends from `TGuideForm` and every frame from `TGuideFrame` ( through `TFormBase` and `TFrameBase` where those are used ), which answer `WM_HELP`.  Windows sends it to the focused control and each control passes it to its parent, so it arrives from any control; it goes no further, or the IDE would open its own help.  `cGuideTopics` maps the class name to a page of the `.chm`, named as `Help/genhelp.py` names it from the heading, and `ShowUserGuide` starts `hh.exe` with `<guide>::/<page>`: a program of its own, so an open guide cannot hold the IDE up, and each F1 opens another window.  **A new window or options page** descends from one of the two and gets a row in the table; a renamed heading of the guide changes its row.  `TestUserGuideDUnitX` fails when either is forgotten.

**Closing a window during a scan** ( 4.4.5 Beta ): the scan pumps messages, so a close can arrive with the scan on the stack.  The window hides, the scan is told to stop, and it releases the form as it unwinds, as `CloseInstance` does.  The Code Quality Analyser's window is kept instead.  Code that runs after a scan must not touch the form when it is no longer the singleton, and a message box there is queued: its message loop would free the form under the click.

**When AppData cannot be used** ( `Main.InitAppDataDirectory` ): if `%APPDATA%\DDevExtensions` is not known to Windows or cannot be created, the settings folder is `%LOCALAPPDATA%\DDevExtensions`, or else `%TEMP%\DDevExtensions`.  A notice names both folders once the IDE is up ( `StartupNotices` ), because every setting is then back at what that folder holds.

**A hook or thread that has to be left behind** ( `Source/Shared/ModulePin.pas` ): when another plug-in has put its own hook over ours, on a function, an import, a call in the IDE's code ( the class completion sort ), an entry of `TLabel`'s method table or the Options dialog's window procedure, ours stays in, because taking it out would destroy theirs; and a file watcher thread that does not end within 5 seconds is left to itself, cut off from the freed watcher.  Only then, and not when the original is back in place already, does `KeepThisModuleLoaded` pin the DLL, so it stays in memory until the IDE's process has ended: the other plug-in, or the thread, would otherwise run into unloaded code.  The debugger output says so.

**Notices at close** ( `TStartupNotices.Drop` ): from the start of the teardown on, a notice goes to the debugger output only; a box would hold up the IDE's close.  What a save finds then ( a damaged settings file, moved aside ) is noted in `<settings file>.found-at-close-32-<process id>-<start>.txt` ( `-64` for the 64-bit IDE; `TConfiguration.KeepProblemsForNextStart` ) and told at the next start.  A note that cannot be read is told without its details and deleted; one that cannot be deleted either waits for a later start.

**Settings that cannot be saved** ( 4.4.5 Beta ): while saves are blocked ( after an import, or a settings file that could not be opened ) `TConfiguration.EndUpdateReportingFailure` says so once for each real change, and OK in the Options dialog shows it.  A save that fails in `TConfiguration.EndUpdate` ( start-up, shutdown ) is noted in `<settings file>.not-saved-32-<process id>-<start>.txt` ( `-64` for the 64-bit IDE ) when a change is really unsaved ( 4.7.24 ).  The IDE's next successful save deletes its own note; otherwise the next start tells the user once and deletes it.  A note whose process still runs is left alone: that IDE may save its change yet.  The process's start time ( 16 hexadecimal digits ) tells it from a later one with the same id.  A note of versions up to 4.1.5 has no process in its name and is always told.

**Characters XML cannot hold**: `SimpleXmlDoc` replaces them in every attribute and text it is given ( `XmlSafeText`: a control character by a space, half a surrogate pair, U+FFFE and U+FFFF by U+FFFD ), because MSXML writes one in an attribute without an error and then cannot load the file.  A library path with one is refused by `CreateBackups` instead: a restore would put back another value.

**F1 in the Options dialog's list of pages** ( 4.4.3 Beta, `Source/Shared/IDE/Options/OptionsListHelp.pas`; no options page ): the list is the IDE's own `IDEVirtualTrees.TVirtualStringTree`, so its F1 never reaches a page of ours.  `TOptionsListHelp` puts itself in front of the dialog's `WindowProc` while the dialog is open, and answers `WM_HELP` only when it came from the list with DDevExtensions or an entry below it selected; anything else goes on to the IDE.  The selected entry is read through RTTI ( `GetFirstSelected`, `NodeParent`, `Text` ), the same in both IDEs; if an update removes one of them, F1 there is the IDE's again and a debug message says so.  The dialog is found through the frame's owners, because the IDE gives the frame its parent only after `FrameCreated`.  When another plug-in has hooked the dialog after us, ours stays in the chain and only passes messages on.

**Tools menu icons** ( 4.0.0 Beta, `Source/MenuIcons.pas`; no options page ): DDevExtensions, IDE Path Sorter, Sort Projects in Group, IDE Path Compactor and Build Statistics have an icon.  `ToolsAPIHelpers.SetMenuIcon` loads it in five sizes ( 16 to 48 ) and gives it to the IDE with `INTAServices.AddImage`, which keeps copies, so ours are freed at once.  An icon that cannot be added leaves the item without one and a note in the Messages view.  To change one, edit `Tools/MenuIcons/make_icons.py` and run it: it writes the pictures, `MenuIcons.rc` and `MenuIcons.res`, which is committed.

**Feature names** for `DDevExtensions.DisabledFeatures`: `ActionHints`, `ActivateProject`, `BookmarkGuide`, `CodeInsightHandling`, `CodeQualityAnalyzer`, `CodeStyleChecker`, `CodeTemplateWizard`, `CompileBackup`, `CompileProgress`, `ComponentSelector`, `Console`, `DeadCodeDetector`, `DebugVisualizerWizard`, `Decirculariser`, `DependencyViewer`, `DfmLinkGuard`, `DfmPasConsistency`, `DSUFeatures`, `EmptyEventHandlerDetector`, `ExternalModMonitor`, `FileActions`, `FileCleaner`, `FocusEditor`, `FormDesigner`, `FormMouseScroll`, `IDEMenuHandler`, `Keybindings`, `LibraryPathSorter`, `MethodSeparators`, `PaletteIconGuard` ( 64-bit IDE ), `ParallelBuild`, `PathCompactor`, `ProjectGroupSorter`, `ProjectSettingsSetVersioninfo`, `ReloadFiles`, `SettingsTransfer`, `SmartDesktop`, `StartParameter`, `StructureViewCollapse`, `TodoAggregator`, `ToolsMenuGuard`, `UnitSelector`, `UnreachableCodeDetector`, `UnusedUnitDetector`, `UsesClauseManager`, `VisualForms`, `WatchPropertyGroups`.

---

## Feature Reference (A-Z)

### Action Hints (New in 4.14.6)

User guide: Users Guide.md, Action Hints.

**Credit:** The idea is XE Plus Pack's Hints ( HelpTipsIDE; Jeremy North, JED Software ); code written by Ian Branch and Claude Code, from their draft for Plus Pack ( Dave Nottage, Delphi Worlds; `PP.ActionHints` ), which was never built.  Scope: a plain VCL hint window of its own showing the action's own text; no JED ScreenTips, no `idehelptips.xml`, nothing written at run time.

`DisabledFeatures` name: `ActionHints`.

#### How it joins the IDE

- It handles `Application.OnShowHint` through a `TApplicationEvents` ( `ActionHintsFeature` ), and only while the event still reaches `TApplicationEvents` handlers ( `ActionHintsCore.IsMultiCasterHandler` ): `Vcl.AppEvnts` takes the event as it initialises, and code that assigns it directly afterwards cuts every such handler off.  If so, the feature says so once in the Messages view, and its options page reads "Not in place".
- A hint someone else has claimed is left alone: one whose control asked for a hint window class of its own, that already carries data, or whose control has a hint of its own in place of the action's ( `ActionHintsViews.HintAction` ).
- The hint window reads only the store our handler filled, and shows it only when it belongs to the hint string it is given, so a handler that changes the hint or its data after ours gets its own text shown, never ours.  The hint is never wider than the monitor: a long title ends in an ellipsis.
- **Teardown:** the application keeps the hint window it last created, which can be a `TActionHintWindow` whose code is in this DLL.  Switched off or unloaded, the feature turns `Application.ShowHint` off and on again ( `ReleaseActionHintWindow` ), which frees that window and creates one of the standard class while our code is still loaded.

#### Requirements

Delphi 13 or later ( V4 ), in the 32-bit and 64-bit IDE alike.  Live-tested 2026-12-15: the Options page reports "In place", and a toolbar button's hint shows the action's own text.

---

### Activate Project (New in 4.6.4)

User guide: Users Guide.md, Activate Project.

**Credit:** The idea is XE Plus Pack's Activate Project add-in ( Jeremy North, JED Software ); code written by Ian Branch and Claude Code, first for Plus Pack ( Dave Nottage, Delphi Worlds ), as `PP.AddIn.ActivateProject`, `PP.ActivateProjectViews`, `PP.ActivateProjectSettings`, `PP.NTAAddInOptions.ActivateProject`.

**Defaults:** feature ON.  Shortcuts: Switch Project `Ctrl+Alt+Shift+D`, Switch Project ( backwards ) `Ctrl+Alt+Shift+B`, Activate Project and Create preview none.  XE Plus Pack's keys are not used where another installed expert already has them: `Ctrl+Alt+A` is GExperts' Insert Date/Time, `Ctrl+Alt+Shift+F` and `Ctrl+Alt+Shift+S` are Refactoring Light's Unit References and Change Signature.

**Location:** Project > Activate Project ( before Project Options ).  Settings: Tools > Options > Third Party > DDevExtensions > Build > Projects.  The four shortcuts: Key Bindings page ( disabled when the feature is switched off ).  `DisabledFeatures` name: `ActivateProject`.

#### How It Works

- The project commands are enabled only with two or more projects in the group.
- **Switch Project** letting go of any one of the shortcut's Ctrl, Alt or Shift chooses ( as Alt+Tab does: by design, releasing one modifier is enough, all need not be let go of ).  A popup larger than the monitor shrinks its pictures one size at a time, and holds fewer buttons to a row, as many as fit at the size reached.
- **A project's picture** is `SwitchProject.png`, `.jpg` or `.bmp` beside the project file ( in that order ), else the main icon of the executable it builds for its active platform and configuration ( read as a resource image, never run ), else its initial.  A damaged picture, a PNG claiming more than 4096 pixels a side, or a JPEG claiming more than 100 million pixels ( `cMaxJpegPixels` ), shows as no picture; a JPEG is decoded as it is loaded, so a damaged one is found there and not while painting.
- **Create Preview from Clipboard** saves the clipboard's picture as `SwitchProject.png` beside the active project, through a temporary file so a failed write never leaves an empty picture ( the temporary file is deleted whatever went wrong ).  A project never saved is refused with "Save ... first"; a clipboard that is busy, or whose picture cannot be read or converted, is reported and nothing is saved.  A picture above 256 pixels a side is scaled down ( `PreviewSize`, `MakePreview` ).
- A list keeps the projects' file names only, never the IDE's project objects; the chosen project is found again by its file name in the group's own list as it is made active ( `ProjectActivation.ActivateProjectFile`, the one way DDevExtensions sets the active project; Switch Project for File uses it too ), so a project closed while a list was open is never handed back to the IDE.
- The shortcuts are the menu actions' own shortcuts, as Plus Pack had them, so they work anywhere the IDE's main menu sees the keys ( the code editor, Project Manager, the form designer ), set again when the Key Bindings page is saved.  The code editor's own key handling swallows such a chord before the main menu sees it ( the live test of 4.6.4: nothing happened in the editor ), so the same keys are also bound as an editor key binding ( `TIndexedLifetime` ), which runs the same action and marks the key handled when it ran ( a disabled action leaves the chord to any other binding ); it is bound again on save and removed with the feature.  In the code editor another editor key binding with the same key may come first.  The actions need no action list: the menu updates them as their submenu opens or a shortcut walks down to them, and each runs its update again before it executes.  A shortcut must hold Ctrl or Alt, or be a function key, and the four must differ; otherwise the page warns and keeps the stored ones.  The page also warns when one of them is another DDevExtensions shortcut; it does not detect a clash with an IDE action or another expert's shortcut ( such as GExperts' ), so check the IDE's own key assignments before choosing one.
- The dialogs take the IDE theme's colours ( `ApplyTheme` ); their classes are not registered with the IDE's theming, which offers no way to take a class out again.
- The menu with its actions ( and so their shortcuts ), the editor key binding and the popup are taken out when the feature is destroyed at wizard shutdown.  The rules are in `Source/ActivateProject/ActivateProjectCore.pas`, the windows in `ActivateProjectViews.pas`, both free of `ToolsAPI` and tested ( `TestActivateProjectCoreDUnitX`, `TestActivateProjectViewsDUnitX` ).  Stored in the `ActivateProject` node of DDevExtensions' XML settings ( `IconSize`, `ButtonsPerRow`, `ActivateShortCut`, `SwitchNextShortCut`, `SwitchPriorShortCut`, `CreatePreviewShortCut` ).

#### The Projects Page

One page for the three features that list projects or name a file's project ( plan item 9 ): Activate Project's picture size and buttons per row, Switch Project for File's "Ask before compiling if the current file is from a different project", and Show Project for Active File.  The last two moved here in 4.6.4 from Compiler Progress and Extended IDE Settings; each is still stored where it was ( `CompileProgress.AskCompileFromDiffProject`, `DSUFeatures.ShowFileProjectInPrjMgr` ), so a value set before 4.6.4 carries over.  Both work in the 32-bit IDE only: in the 64-bit IDE they are greyed, and so is either when its feature is switched off by `DisabledFeatures` ( the hint says which ); a greyed box never changes the stored value.  The page exists only while Activate Project runs: with `ActivateProject` switched off, the two moved options keep their stored values and cannot be edited.

---

### Auto-save After Compile

User guide: Users Guide.md, Auto-save After Compile.

The IDE notifier's `AfterCompile` notes each project's result ( Code Insight compiles are skipped ), and the end of the build ( `IOTACompileNotifier.ProjectGroupCompileFinished` ) calls `SaveAll` once when every project compiled and the build was not a clean or a syntax check ( the mode comes from `ProjectGroupCompileStarted` ), which is why it needs no compile hook and runs in the 64-bit IDE since 2026-12-13.

---

### Bookmark Guide (New in 4.13.5)

User guide: Users Guide.md, Bookmark Guide.

**Credit:** The idea is XE Plus Pack's Bookmark Guide ( Jeremy North, JED Software ); code written by Ian Branch and Claude Code, first for Plus Pack ( Dave Nottage, Delphi Worlds ), as `PP.AddIn.BookmarkGuide`, `PP.BookmarkGuide`, `PP.BookmarkGuideViews`, Plus Pack 1.11.8.  Only the guide strip came over: Delphi 13 draws each bookmark's glyph and marks it on the scroll bar itself, and Parnassus Bookmarks drops and clears bookmarks by a click in the gutter.

**Default:** ON.  No shortcut.

**Location:** `DisabledFeatures` name: `BookmarkGuide`.  Sources: `Source/BookmarkGuide/` ( `BookmarkGuideCore`, `BookmarkGuideFeature`, `BookmarkGuideViews`, `FrmeOptionPageBookmarkGuide` ).  Options page `Bookmark Guide` in the Editor group.

- **Where the mouse counts as on an arrow:** within the column the arrows are drawn in, anywhere left of the text ( `CodeLeftEdge` ), not only within the editor's `GutterWidth`: the column can lie right of that ( 4.7.24 ).
- The preview never takes the focus from the editor.  It goes when the mouse leaves it and the arrow, when a key is pressed, when the editor scrolls, or when Delphi is no longer the active application.
- **Going to a bookmark:** `IOTAEditView.TopRow` and `SetTopLeft` count file lines, while the window's height is in rows, and a folded line takes no row.  `BookmarkGuideCore.TopLineForGoTo` therefore counts up from the bookmark over the lines that are shown.  `ToolsAPI` knows a line's fold only while it is on screen, so `HiddenLinesOf` asks the editor's own `TCustomEditControl.LineIsElided` ( `coreide370.bpl`, looked up by name ); an IDE without it places the bookmark as if nothing were folded.
- **Which row is painted** is told by its rectangle ( `LineState[ row ].WholeRect.Top` ), not by the paint context's `EditorLineNum`: below folded code Delphi gives the line of the file there, not the row on screen ( 4.6.21 Beta ).
- Should the guide ever raise an error, it switches itself off and says so in the Messages view; applying its options again switches it on.

#### Requirements

Delphi 13 or later ( V4 ).  Drawn through the code-editor notifier it shares with Method Separators ( `CodeEditorEventsHub` ), in the 32-bit and 64-bit IDE alike.

---

### Build Statistics

User guide: Users Guide.md, Build Statistics.

Part of the Compilation page's feature ( `CompileProgress`, settings in the `CompileProgress` node ).

**Both IDEs** ( the 64-bit IDE since 2026-12-22 ).  The unit timings come from the compile interceptor ( `CompileInterceptorW.dll`, `CompileInterceptorWx64.dll` in the 64-bit IDE ), which replaces entries of the Pascal compiler's callback table, the `TCallbacks` record returned by `Pascppcominout.GetDccCallbacks` in `delphicoreide370.bpl`:

- **The table has the same 27 entries in both IDEs**, 4 bytes apart in the 32-bit one and 8 in the 64-bit one, so the one `TPascalComInOut` record serves both.
- **The export is spelt differently**: `@Pascppcominout@GetDccCallbacks$qqrv` in the 32-bit IDE, `_ZN14Pascppcominout15GetDccCallbacksEv` in the 64-bit one.  With the wrong name nothing is patched and the window reads "units not timed".
- **A file handle the compiler holds is a 32-bit `Integer` in both IDEs** ( `BFileClose(Integer)`, `BFileRead(Integer, ...)` ).  The interceptor used to hand out the address of its own file object as the handle, which the 64-bit compiler cut to 32 bits: that, not a different table layout, is why it was kept off there.  It now hands out a small number ( from `$40000000` up ) and looks its object up in `TOpenHandles` ( `InterceptDispatch.pas` ), in both IDEs.
- **After a RAD Studio update**, if the window shows "units not timed", check the export's name in `bin64\delphicoreide370.bpl` and `bin\delphicoreide370.bpl` first.
- The interceptor patches nothing when the IDE is not the one it was built for, or the callback table looks different.  It then shows no box: `RegisterInterceptor` returns -1, and the reason is in the debug output.  It is loaded only from the plug-in's own folder; a file there without the expected export is let go again, and the message says it is not the one DDevExtensions came with.  At DLL unload its services are withdrawn but not freed, because a hook may still be running on the compiler's thread.

**Menu item:** added at the end of the Tools menu, not the DDevExtensions submenu; visible only where statistics are available and enabled.

#### How It Works

- The interceptor reports each source's open and close ( `CIO_INSPECTFILENAMES`, `CIO_INSPECTCLOSES` ).  The compiler keeps a source open while it compiles the units it uses, so time is charged to the source opened last; time with none open belongs to no unit.  Build and project limits come from `IOTACompileNotifier`, because the IDE sends every project's BeforeCompile before the first compile and every AfterCompile after the last.  The logic is in `Source/CompileProgress/BuildStatisticsCore.pas` ( tested ).
- `TBuildStatistics.Metrics` ( `TUnitMetricsCache` ) keeps a unit's figures until its file's date changes, because the dialog is freed when it closes and measuring 244 units takes about 250 ms.
- LOC and cyclomatic complexity come from `UnitMetrics`, and only where source is available; an external unit without source shows "-".  Lines of code are non-blank, non-comment lines.
- Cyclomatic complexity bands the dialog documents: 1-10 simple, 11-20 moderate, 21-50 high, 50+ very high.  They are bands for one routine: the list shows the sum over a unit's routines, so do not apply them to it.
- The Build Stats tab filter is All / Project / External; the project's units are registered with the statistics when the compile starts.
- The Style Issues tab ( 3.7.0 ) shows the Code Style Checker's violations from the last compile, with columns Unit, Category ( `NamingConvention` or `AntiPattern` ), Rule, Line, Expected, Actual, Severity ( Warning or Error ).  "Run style check after compile" runs the checker over the project's units after a **successful** compile only; a checker or parse failure is shown in the dialog ( "incomplete" in the tab's name ) and in the Messages view, and never escapes into the IDE's post-compile pipeline.
- The statistics object is lock-protected, so it also takes units compiled on a background compiler thread.
- Parallel Build All's MSBuild processes run outside the IDE, so neither the interceptor nor the compile notifier sees them: such a build is not timed, gets no style check, and leaves the figures of the last build in the IDE as they were.
- `ListKeyPress` makes Enter open the selected row of either list, so Close is not the default button.  A first click on a heading sorts texts and line numbers upwards, times and code figures downwards.
- Export is CSV ( `Export Build Statistics`, `Export Style Issues` ).

---

### Code Quality Analyser

User guide: Users Guide.md, Code Quality Analyser.

**Purpose:** A unified tool to detect common code quality issues including magic numbers, hardcoded strings, commented-out code, exception handling problems, and objects created without a safe clean-up.

**Default:** ON

**Location:** Options > DDevExtensions > Code Analysis > Code Quality Analyser

**Access:** Tools > DDevExtensions > Code Analysis > Code Quality Analyser...

**Settings:** the `CodeQualityAnalyzer` node of `%APPDATA%\DDevExtensions\DDevExtensions<n>.xml` (see [Configuration Files](#configuration-files))

Source: `Source/CodeQualityAnalyzer` (`CodeQualityCore` holds the scanner and `TCodeQualityOptions.Defaults`; `CodeQualityAnalyzer` the plugin, menu item and settings; `FrmCodeQualityAnalyzer` the window; `FrmeOptionPageCodeQuality` the options page).  CSV fields are quoted by `Source/Shared/CsvFormat.pas`.

The results list is virtual ( `OwnerData`, since 4.18.13 ): the form keeps the row order ( `FRows` ) and `ListViewData` supplies only the rows in view.  Adding 16,394 rows one by one had held the IDE's main thread for 9.3 seconds.  `FilterIssues`, `SortIssues`, `IssueCell` and `FindIssueRow` ( typing letters in the list ) are in the core, where they are tested.

#### Issue Categories

| Category | Description | Severity |
|----------|-------------|----------|
| Magic Number | Hardcoded numeric literals that should be constants | Warning |
| Hardcoded String | String literals that should be resource strings or constants; not those of an `external` clause, after `deprecated`, or an interface's GUID, where no resource string can stand | Info |
| Commented Code | Blocks of commented-out code (not documentation) | Info |
| Empty Except | An `except` block or an `on ... do` with no code inside ( `;`, or an empty `begin end`; a comment is no code ).  One with a directive in it is left out, because an include file or the other branch may hold the code ( `IsEmptyStatement` ) | Warning; Info for an `on ... do` that names a class other than `Exception` or `TObject` ( `HandlesEveryException` ).  An empty `else` after the handlers is found when a semicolon stands before it |
| Catch-All Exception | Generic `except` without `on E:` clause | Info |
| Missing Try/Finally | Object creation not followed by try/finally/Free pattern; a local whose type is named like an interface ( `I` and a capital; 4.4.11 ) or declared as one ( 4.1.3 ) is left out, as is a record ( 4.1.2 ).  An inline `var X := Y;` without a type takes that of the parameter or local `Y`, or the one after an `as` that ends the value ( `TypeOfValue`, 4.1.5 ); a function's result, a property or a field gives none.  `DeclaredKind` tells what a type is, and the first that knows the name counts: the unit, the project's units, the list `cRecordsWithCreate`, then the interface sections of the units outside the project that it names in a uses clause ( 4.1.3; `FindUsedSearchPathUnits` looks in the folders of `ProjectSourceDirs`: search path, library path, browsing path ).  A type nested in another is also kept under both names ( `TOuter.TItem` ), and a creation that names both is looked up that way first ( 4.1.4 ).  Otherwise `TDeclaredTypes` goes by name only, so a name that is also a class, or another name for a type, in one of the project's units, or in one of the libraries', stays reported; so does a type whose source is not found, and only a local of the routine is judged ( `IsOwnerHeldTarget` ): a field, a unit variable, a parameter and `Result` belong to whoever holds them.  An inline `var X :=` is judged wherever it stands.  Only an object that is the assigned value itself counts ( `TrackAssignedValue`: directly, through a cast or grouping parentheses, or in either branch of a conditional expression; a cast is told by its name, `IsTypeName` ), not one inside a call's parameters, an index, an array or an operator, nor one in the statement after `for I := ... do`.  Since 4.1.6 an object that is raised, or gets `FreeOnTerminate` set to anything but `False`, is left out everywhere ( `TrackWaitingCreation` ): the routine must not free it.  When the variable is used after the `raise`, the `raise` was conditional and the creation stays reported; **limit:** not when a `try` or a new value for the variable comes first.  A creation inside an open try is judged too ( the same method, 4.7.24 ): it is left out when freed or set to nil in a finally or except section, returned, assigned, passed on, or created with a single name as its only parameter ( taken for an owner ).  A class known to be a component ( `IsComponent` follows the ancestors `TDeclaredTypes` read, up to one of `cComponentClasses`; 4.1.4 ) is left out anywhere when its first parameter is a name other than `True` or `False`, alone or before others; that name is not checked to be a component | Warning |

No category produces Error severity, so the Severity filter offers Warning and Info only.

#### Configuration Options

Defaults are those of `TCodeQualityOptions.Defaults`, which the plugin's `Init` takes over.  Every check is on, except the magic numbers and the hardcoded strings ( off since 4.6.23: on 593 units of real code they were 98 of 100 findings ).  The `CodeQualityAnalyzer` node is written only when the analyser's options page is saved: with the node its values count, without it these defaults.

**Magic Numbers Tab:**
- **Check for magic numbers**: Enable/disable magic number detection (default off)
- **Whitelist**: Comma-separated list of allowed numbers (default `0,1,-1,2,10,100,1000`)
- **Allow in array indices**: Skip magic numbers used as array indices (e.g., `arr[0]`, `arr[1]`)

**Strings Tab:**
- **Check for hardcoded strings**: Enable/disable string literal detection (default off)
- **Minimum length**: Only flag strings of at least this many characters (default: 3)
- **Exclude format strings**: Skip strings containing `%s`, `%d`, etc.
- **Exclude SQL keywords**: Skip strings containing SQL keywords like SELECT, INSERT, UPDATE

**Comments Tab:**
- **Check for commented-out code**: Enable/disable commented code detection
- **Detection threshold**: Minimum score to consider a comment as containing code (default: 3)

**Exceptions Tab:**
- **Check for empty except blocks**: Flag `except...end` with no statements
- **Check for catch-all handlers**: Flag `except` without `on E:` clause; a handler that only cleans up and re-raises
  ( `except Log; raise; end` ) is not one

**Memory Tab:**
- **Check for Create without try/finally**: Flag object creation not protected by try/finally; the records the project or a library it uses declares, well-known RTL records ( `TRect`, `TPoint`, `TPair`, ... ) and `TArray<T>` are not reported

The settings `CheckMemoryLeaks` and `MemoryLeakIgnorePatterns` of older versions belonged to a check that never existed; a settings file that still holds them loads, and they are ignored.

#### Results List Columns

| Column | Description |
|--------|-------------|
| Unit | Name of the unit containing the issue |
| Line | Line number where the issue was found |
| Category | Type of issue (Magic Number, Hardcoded String, etc.) |
| Severity | Info or Warning |
| Description | Detailed description of the issue |
| File | Full path to the source file |

Export CSV writes the columns Unit, Line, Category, Severity, Description, File.  A scan that skips unreadable files gives their number in the summary line and names the first three ( `IssueSummary`; `FoundText` and `UnreadFilesText` in `ResultRows` serve the other code-analysis windows too ).  A new scan keeps the filters; closing the window clears them, because the form is kept.

#### Interpreting Results

Severity levels: **Warning** = likely a real issue (magic numbers, empty except blocks, unprotected creations); **Info** = suggestions that may or may not apply (hardcoded strings, commented code).  Values in `const` declarations are excluded from the magic number check.

---

### Code Style Checker

User guide: Users Guide.md, Code Style Checker.

**Purpose:** Checks code against Delphi naming conventions, custom variable prefix rules, and common anti-patterns.

**Default:** ON (the tool; see the defaults below for the individual checks)

**Location:** Options > DDevExtensions > Code Analysis > Code Style Checker

**Access:** Tools > DDevExtensions > Code Analysis > Code Style Checker... ; with Enabled off, the item shows "The Code Style Checker is disabled. Enable it in the DDevExtensions options."

**Settings:** the `CodeStyleChecker` node of `%APPDATA%\DDevExtensions\DDevExtensions<n>.xml` (see [Configuration Files](#configuration-files))

Source: `Source/CodeStyleChecker` (`CodeStyleCore` holds the checker, `TStyleCheckOptions` and the unit-scope table; `CodeStyleChecker` the plugin, menu item and settings; `FrmCodeStyleChecker` the window, a virtual list whose rows `Source/Shared/ResultRows.pas` sorts and finds; `FrmTypePrefixEditor` the rule editor; `FrmeOptionPageCodeStyle` the options page).

**Defaults (the plugin's `Init`):** Types, Interfaces, Fields, Exceptions and Pointers on; Parameters off; **variable type prefixes off; unit scope names off; anti-pattern detection (master) off**; the five anti-pattern checks themselves on, thresholds 4 / 100 / 6.

#### Standard Naming Convention Rules

| Rule | Convention | Example |
|------|------------|---------|
| Types | Prefix with T | `TMyClass` |
| Interfaces | Prefix with I | `IMyInterface` |
| Fields | Prefix with F | `FMyField` |
| Exceptions | Prefix with E | `EMyError` |
| Pointers | Prefix with P | `PMyRecord` |
| Parameters | Prefix with A | `AValue` (optional) |

An exception class is recognised by its ancestor ( Exception, or a class named as an exception ) and gets the E rule instead of T.  The T rule also covers enumerations, sets and generic types.  It covers an alias too, unless the alias and its target have the same I, P or E ( `IFoo = Other.IFoo`, `PFoo = PInteger`; `Pointer` counts as a P ) ( `KeepsTargetPrefix` ); an alias of an exception gets the E rule.  `CheckParameterLists` checks parameter names and counts them, in one pass.

#### Anti-Pattern Detection (New in 3.7.0)

| Anti-Pattern | Description | Default |
|--------------|-------------|---------|
| Empty Finally | `finally` blocks with no statements; an include file counts as content | Enabled |
| Nested With | `with` statements nested more than 1 level deep | Enabled |
| Deep Nesting | Nesting of `if`, `case`, `for`, `while` and `repeat` exceeding the threshold; `try` and `with` do not count | Enabled (4 levels) |
| Long Method | Methods exceeding line count threshold | Enabled (100 lines) |
| Long Parameter List | Methods with too many parameters | Enabled (6 params) |

All five need the master switch (`CheckAntiPatterns`).  A threshold is the most that is accepted: a method of exactly 100 lines is not reported.

The copied and the exported rows: Unit, Category, Rule, Line, Expected, Actual, Severity, File ( the full path; it has no column in the list ).

#### Anti-Pattern Configuration Options

| Option | Description | Default |
|--------|-------------|---------|
| Check Anti-Patterns | Master switch for all anti-pattern detection | OFF (source) |
| Check Empty Finally | Detect empty finally blocks | ON |
| Check Nested With | Detect nested with statements | ON |
| Check Deep Nesting | Detect excessive control flow nesting | ON |
| Check Long Methods | Detect methods exceeding line threshold | ON |
| Check Long Param Lists | Detect methods with too many parameters | ON |
| Max Nesting Depth | Threshold for deep nesting (1-10) | 4 |
| Max Method Lines | Threshold for long methods | 100 |
| Max Parameters | Threshold for parameter count | 6 |

#### Variable Type Prefix Rules (New in 3.6.0)

An **additional** check, separate from the standard naming rules.  It validates variable names in `var` sections against type-to-prefix mappings.  Unchecked: only the standard rules (T, I, F, E, P, A).  Checked: standard rules plus the variable type prefix rules.

Persisted rule format: `TypePattern=Prefix`, one per line in the editor; a line starting with `#` switches the rule off ( stored as `TypePattern|Prefix|1` entries joined with `;`, `TypePrefixRulesToText` / `TypePrefixRulesFromText` in `CodeStyleCore`; `none` is an empty list, an empty text means the defaults ).  `ParseTypePrefixRules` reads the editor and refuses a malformed line.  `DefaultTypePrefixRules` builds the built-in list of 13 rules, `InitDefaultTypePrefixRules` resets the plugin's own list to it.

**Default rules:**
```
String=s
Integer=i
Boolean=l
Real=r
Double=f
Single=f
Variant=v
Char=c
Currency=r
array of String=sa
array of Integer=na
array of Double=na
array of Byte=na
```

**Features:**
- Supports simple types (String, Integer, Boolean, etc.)
- Supports `array of X` syntax (e.g., `array of String=sa`)
- Same prefix can be used for related types (e.g., `f` for both Double and Single)
- Only checks variables whose types have a matching rule defined; types without rules are ignored
- Settings persist between IDE sessions
- **Conflict detection**: warns when rule patterns could clash (see below)

The default rules are preset with the developer's preferences as examples.

#### Rule Order and Conflict Detection

Type prefix rules use **prefix matching**: a pattern like `TList` matches `TList`, `TListBox`, `TListView`, etc.  **Rule order matters**: the first matching rule wins.

The editor displays a warning if a pattern listed before a longer one it starts would take the longer one's types ( listed after it, it does no harm ):

```
Warning: Rule order matters. "TList -> TListView" - first pattern may match types intended for second.
```

Put more specific rules before general ones:
```
TStringList=sl    <- More specific (check first)
TObjectList=ol
TList=l           <- Less specific (check last)
```

When a type matches a less specific rule but a more specific rule also exists, the violation's Expected column carries `[Note: also matches TStringList rule]`.  With `TList=l` listed before `TStringList=sl`, `MyList: TStringList` reports Expected `l... (for TList) [Note: also matches TStringList rule]`; after reordering it reports `sl... (for TStringList)` with no note.

Simple types such as `Boolean`, `Integer`, `Double`, `String`, `Currency` never conflict because none is a prefix of another.  Conflicts occur only with class-type rules where one pattern starts with another.

**Lowercase prefixes are matched exactly** ( since 3.26.26 ): with `Integer=i`, `iCount` passes and `Item` does not ( it used to, because the comparison ignored case ).  An uppercase prefix ( `F`, `T` ) still accepts either case.  Fields and variables typed `string` are checked too ( since 3.26.26; they were skipped ).

#### Unit Scope Names Rule (New in 3.6.0)

Checks that uses clauses use fully qualified unit names with scope prefixes (`SysUtils` -> `System.SysUtils`, `Classes` -> `System.Classes`, `Forms` -> `Vcl.Forms`, `Windows` -> `Winapi.Windows`, `DB` -> `Data.DB`).  Covers 95 common RTL, VCL, Winapi, Data, and XML units (the table in `CodeStyleCore`).

#### Configuration Options

**Naming Convention Rules** (enable/disable individually): Check Types, Check Interfaces, Check Fields, Check Exceptions, Check Pointers, Check Parameters (off by default).

**Variable Type Prefix Rules:** **Check variable prefixes by type** (master switch), **Edit Rules...** (popup editor `FrmTypePrefixEditor`).

**Uses Clause Rules:** **Check unit scope names**.

#### Results

| Column | Description |
|--------|-------------|
| Unit | Source file name |
| Category | "NamingConvention" or "AntiPattern" |
| Rule | Which rule was violated (TypePrefix, InterfacePrefix, FieldPrefix, FieldTypePrefix, ExceptionPrefix, PointerPrefix, ParameterPrefix, VariablePrefix, UnitScopePrefix, EmptyFinally, NestedWith, DeepNesting, LongMethod, LongParamList) |
| Line | Line number |
| Expected | What was expected (prefix for naming, threshold for anti-patterns) |
| Actual | The identifier or value that violated the rule |
| Severity | Warning or Error |

The window filters on Category (All, NamingConvention, AntiPattern; since 3.7.0), Rule and Severity.  CSV export columns: Unit, Category, Rule, Line, Expected, Actual, Severity.

---

### Code Template Wizard (New in 4.9.4)

User guide: Users Guide.md, Code Template Wizard.

**Credit:** The idea is XE Plus Pack's Code Template Wizard ( Jeremy North, JED Software ); code written by Ian Branch and Claude Code, first for Plus Pack ( Dave Nottage, Delphi Worlds ), as `PP.AddIn.CodeTemplateWizard`, `PP.CodeTemplate`, `PP.CodeTemplateViews`, Plus Pack 1.6.7.

`DisabledFeatures` name: `CodeTemplateWizard`.  The Edit menu item is added after the IDE's Select All item; when none is found only that item is left out, with a note in the Messages view; likewise the Tools item when the DDevExtensions menu is not there.  The Language list is limited to Delphi, HTML, XML, SQL, JavaScript, CSS and INI because the language names the install folder.

#### Writing ( rules the code keeps )

- Before writing, a list names every missing field: name, author, description, file name, folder ( for saving only ), language, delimiter, code, a point with no name, a point holding the delimiter, a point named twice.
- **The folder** ( saving ) must be a full path ( a drive or a share ), hold no character Windows refuses ( `< > " | ? *`, a control character, a colon after the drive ), and be at most 247 characters; the whole path at most 259.
- **The file name** may hold no folder ( no `\` or `/` ), no character Windows refuses ( `< > : " | ? *` or a control character ), no trailing dot or space, and no device name ( `CON`, `NUL`, `COM1` ... ).
- **Never written over unasked:** a different file already at the target is replaced only after Yes ( No is the default ).  Editing a file and writing it back to itself asks nothing, unless the file has changed on disk since it was read ( `TFileSnapshot`: time and size, taken just before the read; `twdAskChanged` ).  When the edited file held parts the wizard does not keep ( an unknown attribute or element, a comment, a second template, a second description, author or code, text beside the code's CDATA, a language the wizard does not know ), those are listed and dropped only after Yes, wherever the template is written ( also under a new name since 4.4.10 Beta ); a question about replacing another file comes after it.
- The template is written to a temporary file beside the target, then moved over it, so a failure leaves the target as it was ( `AtomicFileReplace`, as every feature that saves a file; where its name would pass 259 characters it is a short one, 4.4.10 Beta ).  A target open with changes not saved is refused, and an open one is reloaded after the write.  A failure is reported in a message box with its reason ( a read-only file, a folder that cannot be made, access denied ).
- The elements are written in a fixed order ( description, author, the points, the template's scripts, then code ), whatever order the file had; the IDE reads them by name, not by order.
- After the template is written, the author and folder are remembered; if the settings file cannot be saved, a message says so ( the template stays written ) and the wizard closes.
- The file is UTF-8 without a BOM, in the IDE's own shape: only what the template holds is stated ( no `surround`, `inplace`, `context`, `editable="true"` or `default="false"` when they are the IDE's defaults ), the code in CDATA as typed.
- Changing the delimiter rewrites only the point tokens in the code, and is refused when the new one already stands in the code.  Scripts on points are kept as the file has them but not edited.

#### For a Developer

- `CodeTemplateCore` holds every rule and is free of `ToolsAPI` ( tested in `TestCodeTemplateCoreDUnitX` ): the XML, the checks, `CodeTemplateFileNameProblem`, `CodeTemplateTarget`, `CodeTemplateWriteDecision`, `RememberedSettings`.  `CodeTemplateViews` builds the wizard and New Point windows in code, sized from the IDE's font ( AutoSize labels, rows and buttons from the measured text ); the IDE's services reach it through the context record ( themer, open check, reloader, opener, rememberer ).
- The XML is read and written with the RTL's `Xml.XMLDoc` on the Omni XML DOM ( `Xml.omnixmldom`, no COM ), with `poPreserveWhiteSpace` so a point's text keeps its spaces.
- Everything registered is removed when the feature is destroyed at wizard shutdown: the gallery wizard ( `TGalleryItem` in `Shared/IDE/GalleryItem.pas`, shared with the Debug Visualizer Wizard: by its index, released with `ReleaseAndNil`, never a swallowed failure; detached first, so a gallery call after shutdown does nothing ), the Edit menu item and its action, the Tools menu item.  No IDE module is kept: the active one is looked up inside each call.  Nothing is shown while the expert loads.
- Remembered in the `CodeTemplateWizard` node of the settings file ( `Author`, `Folder` ), only after a new template is written; the folder only when it was saved to a folder.
- The template's scripts are not rewritten when the delimiter changes; `CountScriptsNamingPoints` counts those naming points with the old delimiter, and a message says so.

---

### Compile Backup

User guide: Users Guide.md, Compile Backup.

**Purpose ( mechanism ):** before each compile, writes every modified editor buffer and form that has a file on disk to `<file>.cbk` beside it ( a `.pas` buffer to `Unit1.pas.cbk`, a form to `Unit1.dfm.cbk` ).  The file itself is never written.  Each backup is written to `<file>.cbk.<guid>.tmp` first and then renamed, so a failed write never destroys the previous good backup; a write the disk takes only in part counts as failed ( 4.4.8 Beta ).  Code Insight compiles are skipped.  Settings are stored in the `CompileBackup` node ( `Active`, `DeleteBackupAfterClose` ).  A temporary file left by a crash is deleted at a later backup of the same file, except where the backup's path is so long that it got a short temporary name ( from about 219 characters ): that one stays until deleted by hand.

**Defaults:** ON ( and Delete backup after close: ON ).

**When the backups go:** saving the file deletes its backup; with Delete backup after close on, so does closing it; both also after the feature was switched off.  The files are handled by `Source/CompileBackup/CompileBackupStore.pas` ( tested ): a backup this IDE session did not write ( one a crash left ), or one whose module closed with it left in place ( `TCompileBackupStore.Release` ), is never overwritten or deleted but renamed to the next free `.cbk.1`, `.cbk.2` ... and named in the Messages view; a backup that cannot be written is named there too.  With two IDEs on one file each session finds its own previous backup by its time stamp, also under a numbered name, and deletes that one only.

**IDE autosave:** with the IDE's own Tools > Options > IDE > Saving > Editor files on, the IDE saves every modified buffer ( project or not ) when it compiles, so the backup is deleted as soon as it is written and nothing is left to recover.  Compile Backup is useful only with that option off.

**64-bit IDE:** runs there as well since 2026-12-13 ( proved live: written on compile, deleted on save and on close ).

---

### Compile Progress

User guide: Users Guide.md, Compile Progress.

**Mechanism:** wraps the IDE's native compile-progress dialog ( the `ProgressForm` data export of `coreide`, resolved by name ) and adds a progress bar and Windows taskbar progress ( `ITaskbarList3` ).  Files are counted from the compile interceptor's file-open inspection against the project's `.pas` and `.dcu` names; a background compile shows no modal progress form, so nothing advances there.  On the 32-bit IDE a missing `TProgressForm.StartCompile` gives one line in the Messages view at start-up.  Also in `CompileProgress`: Switch Project for File's compile hook, Build Statistics, Release Compiler Unit Cache, Auto-save, and the "Last Compile" version-info code ( its checkbox and format box are hidden on the page; "Disable Source modified. Rebuild? dialog" is freed by the frame's constructor ).

**Defaults:** ON.

**64-bit IDE:** only the two Release compiler unit cache options are disabled there, with the hint "Not available on the 64-bit IDE"; the progress bar is not shown, because the `TProgressForm` hooks are not installed on Win64.  The compile interceptor ( `RegisterInterceptor` ), the `BeforeCompile` handler and the build notifier are registered there since 2026-12-22, so Build Statistics and the style check after compile work ( see Build Statistics ).

**Location:** the Compilation page is `Tools > Options > Third Party > DDevExtensions > Build > Compilation` ( registered as `Compilation` by `CompileProgress`; group table `OptionsPageGroups.pas` ).

#### Configuration Options ( as stored in the `CompileProgress` node )

| Option | Description | Default in code |
|--------|-------------|-----------------|
| Enable build time statistics | Track compile times and code metrics | ON |
| Show statistics dialog after compile | Auto-show Build Statistics dialog | OFF |
| Run code style check after compile | Run Code Style Checker after successful compile | OFF |
| Release compiler unit cache ... | see Release Compiler Unit Cache | OFF ( "only if memory usage is high": ON ) |
| AutoSave editor files after successful compile | Save all after a successful compile | OFF |

#### Style Check After Compile ( New in 3.7.0 )

1. After a **successful** compilation, the Code Style Checker runs on all project units.
2. Violations ( naming conventions and anti-patterns ) are collected and stored for the **Style Issues** tab of the Build Statistics dialog.
3. It runs silently, with the wait cursor, once the whole build is done.  It takes about two milliseconds a unit ( 244 units in 0.4 s, the 120 units of the VCL in 1.1 s ), so there is no progress window; the checker's own progress callback cannot be used here, because it stops the scan when the project is not the active one.

A failed compilation or a clean skips the style check.  Its own option decides; the checker's Enabled does not.

---

### Component Selector

User guide: Users Guide.md, Component Selector.

**Default:** OFF ( toolbar hidden, no hotkey assigned )

**Location:** Options > DDevExtensions > Forms > Component Selector

**Implementation** ( `Source/ComponentSelector/ComponentSelector.pas` ; checked against the source, which differs from the "searchable popup dialog" this section described before ): `TComponentSelector` creates, on the IDE's `ControlBar1`, a hidden toolbar `ToolBarDDevExtensionsComponentSelector` ( caption `ComponentSelector` ) holding a `TDropDownEdit` named `EditDDevExtensionsComponentSelector`.  Without a `ControlBar1` nothing is built and the options page is not registered.  The list is built at drop-down from the IDE component palette ( `GetComponentPalette`, `GetPaletteCategories` ); typing restarts a 170 ms filter timer.  Picking an item calls `SelectComponentPalette`: a click selects the palette item, Enter also releases the selection so a click on the form drops it.  The hotkey is a `TAction` on the IDE's action list that focuses the edit and drops its list down, only while the toolbar is visible ( the same key is bound in the code editor by `TEditorShortCut`, `IDEMenuHandler.pas`, which takes a chord before the menu sees it ); the action is disabled otherwise.  It needs Ctrl or Alt, or a function key ( `IsUsableShortCut` ): as an IDE-wide action a bare key would stop working in every IDE dialog.  The page refuses any other with a message ( `AcceptedShortCut` ), and `SetHotkey` turns one stored by an older build into none.  Enter applies a filter still waiting for the timer first.  The options page reads and writes the toolbar itself ( `Active` = toolbar `Visible` ).

Stored in the `ComponentSelector` XML node: `ToolbarStored`, `ToolbarLeft`, `ToolbarTop`, `ToolbarVisible`, `SimpleSearch`, `SortByPalette` ( default True ), `Hotkey`.  A first start with no node imports the old registry settings once.  The edit's option boxes are set only after the load, because setting one fires `OnOptionsChanged`, which would save the defaults over values still to be read.  A toolbar that was dragged, or shown or hidden from the IDE's own menu, is saved when its window goes ( `ToolbarGoing`, from `WM_DESTROY` of the edit ): when the IDE's main form is freed first, the toolbar has gone before `TComponentSelector.Destroy`.  The shortcut is registered with `ShortCutUses` ( source `cComponentSelectorShortCuts` ) for clash warnings on the page.

---

### Confirm Ctrl+F1 While Debugging

**Mechanism:** `TDSUFeaturesConfig.SetConfirmDlgOnDebugCtrlF1` hooks `TCustomEditControl.HelpKeyword`.  Default ON, 32-bit IDE only.

User guide: Users Guide.md, Extended IDE Settings.

---

### Console (New in 4.12.5)

User guide: Users Guide.md, Console.

**Credit:** The idea is XE Plus Pack's ConsoleIDE ( Jeremy North, JED Software ); code written by Ian Branch and Claude Code, first for Plus Pack ( Dave Nottage, Delphi Worlds ), as `PP.AddIn.Console`, `PP.ConsoleSession`, `PP.ConsoleSettings`, `PP.ConsoleViews`, Plus Pack 1.10.8.  XE Plus Pack's command quirks are dropped: every command goes through the shell.

- An IDE menu item that cannot be found ( a later IDE renaming it ) is left out with a note in the Messages view; the Tools items remain.  The IDE menu items are `ViewToolWindowsItem` and `RunRunNoDebugItem`; the run parameters are read from the IDE options `Debugger_RunParams`, `Debugger_HostApplication` and `Debugger_CWD`.  `Debugger_EnvVars` is read only to say in the window that the variables are not used: set in the shell, they would stay there for whatever is run next.
- `DisabledFeatures` name: `Console`.
- The shell runs hidden, behind pipes, in a Windows job that ends it and everything it started when you press Stop or the IDE closes; nothing is left running behind the IDE.
- When the shell ends, the window says whether a program it started is still running ( `TConsoleSession.ProgramsLeft`, which reads the job's process list ).  The console host is not counted, nor is a process that already has an exit code: one that is ending can refuse its name with "access denied", as a protected program does ( since 4.18.12, `ProcessIsRunning` in `Shared/ChildProcessJob.pas` ).
- The shells are found only in fixed places ( `ComSpec`, the system folder, the full-path folders of `PATH` for pwsh ), never in the IDE's current folder.  The Microsoft Store's PowerShell 7 is an app execution alias, which `CreateProcess` starts but nothing can open as a file, so `TFile.Exists` says it is not there: `ProgramExists` accepts that kind of link by its reparse tag.
- The shell is cmd until another is chosen.  Kept in DDevExtensions' settings file, node `Console` ( see [Configuration Files](#configuration-files) ); a value that cannot be used ( an unknown shell, an empty font name, a size out of range ) reads as its default.
- Run in Console: the parameters are read by the shell, not passed on untouched as the IDE's own Run passes them: cmd expands `%NAME%` and acts on `&`, `|`, `<` and `>`; PowerShell is given them after `--%`.  The make's progress dialog closes by itself on success.  The parameters are the Start Parameters choice when there is one ( `TStartParameterControl.GetActiveParams`, in both IDEs ), else the project's.  A program or folder path with more than one percent sign is refused for cmd, which expands `%NAME%` inside quotes too ( `CmdCouldExpand` in `Source/Shared/ChildProcessJob.pas`, the rule Execute as Admin uses ).  So is a network working folder, which cmd cannot make its current one; `pushd` is not used, because the drive it maps would stay behind when Stop ends the shell.  `CheckRunProgramPaths` refuses both before the make, and so is a package or DLL without a host application.
- A command holding a character the console's code page ( the OEM one ) cannot carry is refused, rather than sent with the character changed.  `cls` ( and in PowerShell `clear` and `Clear-Host` ) clears the window: a shell behind a pipe cannot.  While a program runs it is sent as the program's input ( `TConsoleSession.ClearsWindow`, which knows a PowerShell prompt after a program's text and in a place that is no folder too; `AtPrompt`, for Run in Console, stays strict ).  The window only adds text: a line redrawn with a lone CR or backspaces is shown again on a new line ( `TConsoleTextDecoder.AddToLine` ).  The output keeps the last million characters or so.

#### For a Developer

- `ConsoleCore` is the engine, free of `ToolsAPI` ( tested in `TestConsoleCoreDUnitX`, including live cmd and Windows PowerShell sessions ): the shells and their command lines, the run command, the decoder, the history, the output buffer, the settings ( `TConsoleSettings.FromStored` ) and `TConsoleSession`.  The shell is started by `StartChildInJob` ( `Shared/ChildProcessJob.pas`, which Parallel Build uses too ): suspended in a kill-on-close job, inheriting only its two pipe ends ( `PROC_THREAD_ATTRIBUTE_HANDLE_LIST` ), and every step checked.  A reader thread decodes what the shell writes into `TConsolePendingOutput`, bounded at 262,144 characters: when it is full the reader waits, the pipe fills and the shell waits.  `TConsoleUpdater` hands it over by one queued call at a time, 32,768 characters at most, then pauses as long as the call took and at least 50 ms.  It also watches the shell's process and reports its end after the last output, whoever still holds the pipe.  A writer thread sends the input.  The destructor cancels the threads' I/O ( `CancelSynchronousIo` ), so closing the IDE cannot hang on a pipe another process inherited.
- PowerShell is started with `-NoLogo -NoProfile -File -`, which prints its own prompt; no prompt command is sent.  `. $PROFILE` typed there loads the profile ( tried with both PowerShells on 2026-12-25 ); Windows PowerShell refuses it while the execution policy is `Restricted`.  Windows PowerShell starts without the IDE's `PSModulePath`: an IDE started from PowerShell 7 holds that one's, whose modules Windows PowerShell finds and cannot load.
- `ConsoleViews` is the window's frame, built in code; `ConsoleFeature` is the feature, in two loaders like Watch Property Groups: the dockable form is registered inside `InitWizard`, the actions and menu items once the main form is up.

---

### Visual Forms (New in 4.19.14)

User guide: Users Guide.md, Visual Forms.

**Credit:** The idea is XE Plus Pack's Visual Forms ( Jeremy North, JED Software ); code written by Ian Branch and Claude Code, for the plain VCL.

- `DisabledFeatures` name: `VisualForms`.  Settings node `VisualForms` ( `ThumbWidth` 160, `ThumbHeight` 100, `ZoomPercent` 20, `Layout` `vflFitWidth`, `PerRow` 4, `CaptureOpenForms` True, `AskAfterSave` False, `ShortCut` Ctrl+Shift+F12, `PictureFolder` empty for `%APPDATA%\DDevExtensions\VisualForms`, `ShowToolbar` True, `ShowStatusBar` True, `ShowPreview` True, `PreviewNeedsCtrl` True, `ProjectInCaption` True, `Messages` `vfmProblems` ).
- **Caption** ( 4.28.16 ): `ShowCaption` sets the caption of the frame's own form ( `GetParentForm( FFrame, False )`, never the window it is docked in ) to `VisualFormsCore.WindowCaption( FProjectFile, ProjectInCaption )`, when the IDE hands the frame over, when the window is shown ( the IDE may hand the frame over before placing it ), when the project changes and when the options are saved; `GetCaption` gives the IDE the same caption.  XEPP's other two General options are not carried:  "Show Toolbar Captions", because the toolbar's buttons are words only, and "Show hints for context menu items", which XEPP saved but never read.
- **Messages** ( 4.27.16 ): every note goes through `Note( vfnProblem | vfnActivity, Text )` in `VisualFormsFeature`, which asks `VisualFormsCore.NoteWanted` against the `Messages` setting ( `vfmNone`, `vfmProblems`, `vfmActivity`; before the feature starts and after it stops, `vfmProblems` ) and writes with `ToolsAPIHelpers.NoteInMessageGroup` to the `Visual Forms` tab, looked up at every note and made when missing; a problem also calls `ShowMessageView` on it, except while `Quiet` ( `FQuiet` > 0, around `CaptureOneOpenForm` and `InstallMenus`, which work by themselves ), so an automatic capture that fails at every save never takes the focus.  Activity notes: a picture taken ( `CaptureModule` ), replaced, the replacements forgotten, the pictures deleted, and Capture All's total in `EndCapture` ( `FAllCount`, `FAllTaken`, `FAllStopped` ).  The forms Capture All left out because of changes not saved are collected in `FAllLeftOut` and named there in one problem note ( `VisualFormsCore.LeftOutText` ).  XEPP's levels 1 to 3 were its own trace ( notifier counts, which routine called which ) and are not carried; its `vfmsgs.txt` was switched off in XEPP itself.
- **Larger picture and tips** ( 4.26.16 ): `GridMouseMove` sets the grid's `Hint` from `HintFor` ( name, `VisualFormsCore.KindText`, file, `PictureStateText` ) when the cell under the mouse changes, with `Application.CancelHint` so the new words show; and calls `ShowPreviewAt`.  That shows `TVisualFormPreviewWindow`, a `THintWindow` descendant ( no focus, topmost ) made on first use and owned by the frame, with the form's picture from presenter `TryThumbnail` fitted to `cPreviewWidth` x `cPreviewHeight` ( 320 x 240, XE Plus Pack's size; a smaller picture keeps its own size ), placed by `PreviewPlacement` beside the cursor inside the monitor's work area.  It is shown with `SetWindowPos( HWND_TOPMOST, SWP_NOACTIVATE or SWP_SHOWWINDOW )`, never `ActivateHint`, and hidden as Ctrl is let go ( `GridKeyUp` ), the mouse leaves the grid or a button is pressed, the list changes, or the options turn it off ( `SetPreview` ).  A picture is read once while the mouse stays on its form, and a form found to have none ( `FNoPreviewIndex` ) is not read again until the list, the layout or a picture changes.  A 100 ms watch ( `CheckPreview`, its timer made on first use so the loader stays the frame's first `TTimer` ) hides it once the IDE is not in front, the mouse is not over the grid ( `WindowFromPoint` ) or, when needed, Ctrl is up: the key events miss Ctrl let go in another window and Alt+Tab.  The window's `ParentWindow` is `Application.Handle`, as `ActivateHint` sets it; the grid's tip is cleared while it shows; zooming, `ChangeLook` and scrolling ( `OnTopLeftChanged` ) hide it.  Pressing Ctrl over a form shows it at once ( `GridKeyDown` ).  Not carried from XE Plus Pack: the preview's size and aspect options ( the aspect is always kept ).
- **Asking after a save** ( 4.25.16 ): with `AskAfterSave`, `CaptureOneOpenForm` asks ( `Confirmed`, which holds `FBusy` while the box is up ) before taking again the picture of an open form that has one and is no longer current ( its file was saved since, mostly; a reload from outside counts too, hence the wording "out of date" ).  The answer, Yes or No, is kept by `VisualFormsCore.TVisualFormSaveAnswers` against the file's stamp, so it is asked once a save and a Yes whose capture fails is not asked again every second.  After the box the tick ends: the IDE ran on behind it, so the next tick checks the form again from the start; the answers are cleared with the project.  A form with no picture, Capture Form and Capture All never ask.  The options page offers the box only while `CaptureOpenForms` is ticked.
- **Options page** ( 4.20.16 ): Forms > Visual Forms ( `FrmeOptionPageVisualForms` ).  Each stored value is brought into its range by `TVisualFormsLook.Make` ( width 40 to 800, height 1 to 800, the page taking 20 or more unless the stored one is lower, step 5 to 100 %, 1 to 50 to a row, an unknown layout fits the width ).  `ApplySettings` puts them into effect at once, redoing only what changed: the frame's `ChangeLook` ( a new size reads every thumbnail again ), the action's shortcut, and the code editor binding only for a new key ( the IDE rebuilds its keymap ).  A picture folder is checked by `PictureFolderProblem` ( a whole path from a drive or a share, no wildcard, no colon past the drive's ); the timer takes a changed one up at its next tick through `ChangeProject( '' )`.  A drive root keeps its backslash ( `PictureFolder` ): `TPath.Combine( 'C:', ... )` would be relative to that drive's current folder.
- **Window commands** ( 4.21.16 ): **Copy Form** ( Ctrl+C, handled in the grid's `OnKeyDown` as Enter and F5 are ) reads the full picture with `TryLoadPicture` and gives it to `Clipboard.Assign` as a `TBitmap` ( Windows adds the device-independent formats ).  **Print Form** asks with `TPrintDialog`, then prints the form's name and its picture half an inch in from the printable edges: `PrintPlacement` puts it at its real size ( `cPictureDpi` 96, the IDE being DPI-unaware; each axis at the printer's own resolution, `LOGPIXELSX` and `LOGPIXELSY` ), shrunk to the room below the title, never enlarged, centred; `DrawStretched` draws it with `StretchDIBits` in `HALFTONE` mode, which printers take where a copy from a screen bitmap may be refused.  `BeginDoc` raises nothing when Windows refuses the job ( it leaves `Printing` False, as Cancel in a print-to-file printer's Save As box does ), so that case prints nothing and says nothing; `Abort` is called only while `Printing`, since it raises otherwise.  `FBusy` is held for the whole print, because the VCL's `AbortProc` lets messages through while a page spools.  **Inherit from this Form** hands `TVisualFormsInheritCreator` ( `sForm`, ancestor = the form's name, owner = the active project, every source nil so the IDE writes the unit and form ) to `IOTAModuleServices.CreateModule`, as XE Plus Pack's `TVFCreateModule` did.  Given no source of ours the IDE writes `class( TAncestor )` but names only its standard units ( found live ), so `UseAncestorUnit` then adds the ancestor's unit to the new unit's interface uses, planned by Use Unit's `PlanUseUnits` and applied by `ApplyUsesEdits`; a unit it cannot read or change safely is said in the Messages view.  The creator is held in a local interface first ( an object made inside a `const` interface argument has no reference of ours ); Inherit is refused while Capture All runs; the IDE's own refusals go to the Messages view, but an access violation, invalid pointer, out of memory or failed assertion goes on to the IDE.  **Show Open Forms** toggles the Open only box.  Copy and Print are enabled only when `HasPicture`; a failure of any of them goes to the Messages view.
- **Toolbar and status bar** ( 4.24.16 ): `tbrMain` ( a `TToolBar` of caption-only buttons sharing the menu's handlers ) and `stbStatus` ( a `TStatusBar` in place of the old label ), both built in code.  The buttons are made in `Attach`, not `BuildControls`, because a `TToolButton` needs its toolbar's window and the IDE makes the frame without a parent; they are added right to left.  `EnableButtons` enables Open by a chosen form, Capture Form by that and `FCapturing`, Capture All and Stop by `FCapturing`; `MenuPopup` does the same for the menu.  Panel 0 is the count, that the picture record cannot be read ( `ShowUnreadable` ), the capture progress, or that Capture All found nothing to take ( `ShowCount`, `ShowCapturing`, `ShowAllCurrent`; `ShowChosen` puts the count back ), panel 1 the chosen form's picture ( `ShowChosen`: presenter `PictureState`, worded by `VisualFormsCore.PictureStateText`; the feature reads the record, `FileAge` of the picture and `IsCurrent` ), panel 2 the thumbnail size.  `ShowChosen` runs from `SelectForm` ( `OnSelectCell` ), `ChooseIndex`, `PictureChanged`, `ChangeLook` and the zoom commands, once a choice: while `FChoosing` is set ( `ChooseIndex` and `ArrangeGrid` moving the cell ) the cells passed on the way are not reported, and nothing is read while the status bar is hidden ( each read costs a few file-system calls ).  A frame the IDE makes again during Capture All is told how many are left ( `ShowLeft` in `FrameCreatedByIDE` ).  **Default Size** sets `cDefaultThumbWidth` x `cDefaultThumbHeight` ( 160 x 100, also the `Init` defaults ).  The menu's **Toolbar** and **Status Bar** call `ShowChrome` and `ChromeChanged`, which keeps the settings `ShowToolbar` and `ShowStatusBar` ( default True ); the feature applies them after `Attach`.  XE Plus Pack's Stay on Top and Dockable are not carried: the IDE's docking owns both for every tool window.
- **Designer verb** ( 4.23.16 ): **Capture Form** on the form designer's right-click menu is `TVisualFormsDesignerVerb`, a `TSelectionEditor` registered for `TComponent`, so it is offered whatever is selected.  `GetVerbCount` is 1 only when the designer's root is one of the active project's forms ( `IsProjectForm`, which asks the project itself: the window's list is kept up to date only while the window shows ): the module is found by its form editor's root component ( `INTAComponent.GetComponent = Designer.Root` ), never by name, since two open projects can each have a Form1.  `PrepareItem` greys it out while Capture All runs, a picture is being taken or a question is open ( `IsBusy` ).  `ExecuteVerb` queues `CaptureForm` with `TThread.ForceQueue`, so the popup is closed before the picture is drawn; `CaptureForm` lists the active project's forms first, so it works with the window closed.  DesignIntf has no unregister for one editor: the IDE frees a package's editors by their group ( `FreeEditorGroup` in `DesignEditors` ), so `RegisterDesignerVerb` saves `System.Classes.CurrentGroup`, opens a group with `NewEditorGroup`, registers, and puts the old group back; `UnregisterDesignerVerb` frees that group.  Registered in `InstallLate`, taken out in `UninstallLate`, which the destructor calls too.
- **Replacements and removal** ( 4.22.16 ): **Replace Picture** ( enabled for a chosen form while `Clipboard.HasFormat( CF_BITMAP )` ) reads the clipboard with `TBitmap.Assign( Clipboard )`, which gives a `pfDevice` bitmap whose alpha bytes are ignored, so it is made `pf24bit` before `SavePicture`.  `NewReplacementPreview` shows it ( `Proportional`, never `Stretch` ); OK stores it with `IsReplacement` through `TVisualFormCache.StorePicture`, which puts the old picture back when the new one cannot be written or recorded.  `IsCurrent` is True for a replacement, so Capture All passes it over; `CaptureOneOpenForm` skips `IsReplaced` forms, and the form is dropped from `FDrawnFrom` so a reload is no reason to capture it; Capture Form asks ( `MessageDlg`, No by default ).  **Clear Replacements** is `TVisualFormCache.ClearReplacements`.  **Remove Visual Forms** is `TVisualFormCache.Clear`: the index first ( so a picture that cannot be deleted is only a stray file ), then every recorded picture, counting failures into one `EOSError` raised after the rest are gone, then `RemoveDir`, which leaves a folder holding files the cache did not write.  Both refuse while Capture All runs and are enabled by `ReplacementCount` and `Count`.
- **Shortcut** ( 4.20.16 ): `ShortCut`, edited on the Key Bindings page, set on the action and bound in the code editor ( `TVisualFormsBinding`, as Watch Property Groups ), registered with `ShortCutUses` as `VisualForms`.  The default is XE Plus Pack's Ctrl+Shift+F12; the shortcut audit found no clash.
- **No notifier is registered** with a form, an editor or a project.  A timer, running while the window exists or a capture waits for its designer, looks once a second, at no more than 8 open forms each time: it lists the project's forms again when a file was opened, closed, renamed, added or removed, or when a form that had no file yet was first saved ( `FAwaited` ), and takes the picture of one open, saved form whose file date differs from the one its picture was taken from.  A form whose capture failed is left alone until its file changes or the list is refreshed.  Nothing is done behind a modal dialog, where a form may be half loaded, nor, for the open forms, while another program is in front: the IDE loads files changed outside it when it comes forward.  A form it loaded again is drawn again ( `LoadedAgain` ).  What is left open: an open form whose file another program changes while the IDE is in front, or during a capture of every form, and which the IDE does not load again in the same session, keeps a picture of the older form; Capture Form takes it anew.
- **An index that cannot be read** ( held by the other IDE, mostly; or a disk error ) is tried again at the next two ticks, then said once in the Messages view and tried every half minute ( `TVisualFormIndexRetry` ); the status bar says so meanwhile.  Refresh, Capture Form and Capture All try at once, and the last two say in the Messages view when it still cannot be read.
- The window's own settings ( thumbnail size, toolbar, status bar ) are saved by `SaveSettings`; a failure goes to the Messages view, never to an exception box.
- A form's picture follows its own `.dfm` alone: a change to an ancestor form or to an embedded frame does not mark its descendants' pictures as out of date.
- **A form is drawn, not copied from the screen** ( `DrawnPicture` ): `PaintTo` with the bitmap's `TCanvas`, never its handle, which would leave most child controls out.  `PaintTo` draws a frame of its own, 1 or 2 pixels, in place of the window's borders; the picture is the client area alone.  A data module is drawn from the designer's window that holds it; the icons of its components are windows unknown to the VCL, which `PaintTo` leaves out, so `PrintWindow` draws them one by one ( `AWithForeign` ).  It draws only a window that is showing, so the timer leaves a data module alone until its designer is, and a capture asked for shows the designer first.  The IDE shows one that is already open only after the call returns, so the capture waits for it over the next timer ticks ( `FWaitingFile`, at most `cMaxWaits` ) and pumps no messages itself.  If the window is destroyed in that time, the capture is stopped at the next timer tick ( `FStopWanted` ), which closes the data module; never in the frame's destructor.  If the project changes, it stays open.
- **Capture All** opens each form whose picture is missing or out of date, one per timer tick so the IDE stays usable, and closes it again only when it was not open before and the IDE did not change it.  The ancestor forms the IDE opens by itself with them stay open: whether a form open in the IDE needs one cannot be known for certain, and closing it under such a form is worse than leaving it.
- The pictures are in `%APPDATA%\DDevExtensions\VisualForms`, a folder per project named after it and a hash of its path, each picture named after its form file and a hash of that path, with an index of what each was taken from.  When the list changes, `TVisualFormCache.Tidy` gives the picture of a form file that is gone to the one listed form of the same name without a picture, or deletes it.  A replacement, and anything whose folder is missing, is kept.  The frame drops thumbnails out of view above `cMaxThumbBytes` ( 64 MB ).  The size is stored by `FSaveTimer`, a second after the last zoom step.

#### For a Developer

- `VisualFormsCore` holds the rules ( cache, filter, search, layout ), `VisualFormsPicture` draws, saves and shrinks, `VisualFormsViews` is the window's frame: all free of `ToolsAPI` and tested ( `TestVisualFormsCoreDUnitX`, `TestVisualFormsPictureDUnitX`, `TestVisualFormsViewsDUnitX` ).  `VisualFormsFeature` is the IDE side, in two loaders like Watch Property Groups.
- The frame reads thumbnails one a timer tick, the last drawn first, and only for forms in view: about 14 ms each, so a hundred at once would hold the IDE for over a second.
- `StretchDraw` ignores `HALFTONE`, so `ShrunkPicture` calls `StretchBlt` itself.

---

### Dead Code Detector

User guide: Users Guide.md, Dead Code Detector.

**Purpose:** Finds procedures, functions, and fields that are never referenced.

**Default:** ON

**Location:** Options > DDevExtensions > Code Analysis > Dead Code Detector

**Access:** Tools > DDevExtensions > Code Analysis > Dead Code Detector...

Source: `Source/DeadCodeDetector` (`DeadCodeCore` analyser, `DeadCodeDetector` plugin and settings, `FrmDeadCodeDetector` window, `FrmeOptionPageDeadCode` options page).  The window derives from `TFormScanResults` ( `Source/Shared/IDE/FrmScanResults.pas`: scan guard, cancel, sort, copy, export ); files are read through `Source/Shared/PascalParser/ProjectSources.pas`; rows are written by `Source/Shared/CsvFormat.pas`.

**Opening a result after an edit** ( 4.4.11 ): each scan keeps one hash per line of every unit it read ( `TScannedLines`, `Source/Shared/ScannedLines.pas` ), and `OpenScannedLine` compares them with the unit as it is now.  Lines above the first change and below the last are certain; one between two changes is found by its text when that is unique in both; otherwise the old line opens and a message says so.  The Code Quality Analyser and the Code Style Checker, whose windows are not `TFormScanResults`, use it too; Build Statistics does not.

#### What It Detects

- Unused procedures and functions, including methods (reported since 3.24.16)
- Unused private fields
- Unused protected fields

An interface's own methods are never reported: their order is the interface's method table ( 4.0.2 ).  A reference anywhere in the project counts, including other units, descendants elsewhere, properties of interface-section classes, the project file, include files and the names in form files; a method's own implementation header does not.  When a file cannot be read, only private and unit-local symbols are reported, since nothing outside their unit can use them; the summary line gives their number and names them; an include file used by several units counts once.  Nothing at all is reported of a unit whose own form or include file exists but could not be read ( `MarkIncomplete` ): that text may use its private names too.

**Units on the search path:** a unit the project uses but does not list is read for references, never reported, when it is found in the project's folder or its unit search path ( `IdeUnitSource.ProjectSearchDirs` ) and can see a project unit, by its uses clauses or through another such unit ( `FindSearchPathUsers`, `ScanOutsideUnit` ).  Its classes and interfaces join the project's: one that descends from a project class may implement an interface with the methods it inherits, so those are not reported.  They never make a name of the project's known: an interface or ancestor the project does not declare stays unknown, because it may be another library's of that name ( `TDeclaredType.OutsideUnit` ).  The IDE's library path is not searched.  Measured on two applications of 65 and 75 units: 39 to 45 units read, 5 to 7 of them scanned, 67 to 82 ms more ( the scan of the project itself took 243 to 307 ms ).

#### What It Ignores (Automatically)

- Virtual/override methods (may be called polymorphically)
- Abstract methods
- Constructors and destructors
- Event handlers (OnClick, etc.)
- Published members (used by RTTI), the default section of a class that streams included
- Public methods of a class whose unit, or that of an ancestor, has `{$METHODINFO ON}` (called by name).  An ancestor is seen in the scanned units only, except the RTL's `TRemoteDataModule` and `TMtsDataModule` ( `MethodInfoAncestors` ).  **Limit:** public methods of a class that gets method information from another library's class ( one found through the IDE's library path only ) are reported; put `{$METHODINFO ON}` in the class's own unit, or its names in the Ignore List
- `procedure Register;` without parameters, empty brackets included, in a unit's interface (the IDE calls it when it loads a design-time package)
- Message handlers, and members carrying an attribute (used through RTTI, not by name)
- Interface implementations; when a class names an interface the project does not declare, none of its methods is listed
- The standalone routines of a unit that links an object file ( `{$L}`, `{$LINK}`, in the unit or a file it includes; `ReadUseDirectives` ): the object may call them ( `malloc`, `memcpy` ), and the unit does not link without them.  **Limit:** a routine the object finds in another unit is reported when nothing names it

#### Configuration Options

- **Enabled**: Master switch
- **Check Procedures**: Detect unused procedures/functions
- **Check Fields**: Detect unused fields
- **Ignore List**: Patterns to skip, whatever their case, with any number of `*` at any place (`UseUnitCore.MatchesWildcard`); the default list is Create, Destroy, Initialize, Finalize, `*Click`, `*Changed`, `*Execute`, `*Update`

Wildcard examples: `*Click`, `*Change`, `*Execute`, `Get*`, `Set*`.  The results menu's "Add to Ignore List" adds the name of every selected element (the part after any `Class.`) to the plugin's `IgnoreList`; when the settings cannot be saved, the message says that the names apply for this session only, and why.

#### Results

| Column | Description |
|--------|-------------|
| Unit | Source file name |
| Type | Procedure, Function, or Field |
| Name | The unused element |
| Scope | private, protected, public, published, unit or interface |
| Line | Line number |
| Reason | "Never referenced"; with "(check layout)" for a field that has a referenced, or a public, published or default-section, field after it in the same class ( `UsedFieldFollows` ): in a class that mirrors another's layout, deleting it moves that field.  **Limit:** trailing fillers are not marked, nor is one whose later fields all have an attribute or could not be judged; class variables can be marked without need.  A typed constant of a class is no field: it is neither listed nor counted as a later one ( `TTypeBody.InConsts` ) |

The window filters on Type (Procedure, Function, Field) and Scope (private, protected, public, unit, interface).  CSV and clipboard columns: Unit, Type, Name, Scope, Line, Reason, File ( the full path ).

---

### Debug Visualizer Wizard (New in 4.11.5)

User guide: Users Guide.md, Debug Visualizer Wizard.

**Credit:** The idea is XE Plus Pack's Debug Visualizer Wizard ( Jeremy North, JED Software ); code written by Ian Branch and Claude Code, first for Plus Pack ( Dave Nottage, Delphi Worlds ), as `PP.AddIn.DebugVisualizerWizard`, `PP.DebugVisualizer`, `PP.DebugVisualizerViews`, Plus Pack 1.9.8, with the source it generates written anew in 4.4.17 from Embarcadero's own visualizer samples ( `IOTADebuggerVisualizer250` ) and compiled in.

`DisabledFeatures` name: `DebugVisualizerWizard`.  The Tools menu item sits after Watch Property Groups; when the DDevExtensions menu is not there, the item is left out with a note in the Messages view.

#### Rules the generator keeps

- Every page's problems are listed before Next; generation refuses a spec with any.  Refused: an output folder that is not a full path or holds a character no folder may ( the Code Template Wizard's rule ), a file or package name Windows keeps for a device ( `CON`, `PRN`, `AUX`, `NUL`, `COM1`-`COM9`, `LPT1`-`LPT9` ), a class, file or package name the generated code uses itself ( `BorlandIDEServices`, a ToolsAPI interface, `rtl`, `vcl`, `designide`, ... ), a name or class name over 150 characters ( each goes whole on a source line, the name escaped in a comment, and the compiler refuses a line past 1023 characters ), and a package description holding a `}`.  Every other long text is cut into literals of 120 characters, one per source line.  An open generic is marked as one: empty or single-letter parameters, `TKey`, `TResult`, `T1` to `T5`, and `TValue` beside one of these ( alone it is `System.Rtti`'s type ).
- The files are written all or none: each to a temporary file, then into place, a replaced file kept as a backup until all are in; on any failure the folder is put back as it was, and the folders made for the files are taken out again, each only when it is empty.  A file another program holds is tried again for a quarter of a second while putting back; when it stays held, the user's own file is kept as `<name>.bak-XXXXXXXX.dvtmp` and the message names it.  Every path, with its temporary name, must fit in 259 characters; a longer one is refused before anything is written.
- The frame's Evaluate method reads up to 64K characters and marks a longer value as cut ( `sValueCut` ).
- With **Open in the IDE**, the package joins the project group and the units open; your project is not closed.

#### Uninstalling a generated visualizer

Close its viewer windows before uninstalling its package.  Plus Pack recorded that uninstalling with a viewer open could fault the IDE ( cause still unknown ).  The generated unit closes every viewer in its unregister and finalization.  When one raises, or a window still holds one, it loads its own package again, so the code stays in memory, and says so in the Messages view.  DDevExtensions keeps no reference to a generated viewer.

#### For a Developer

- `DebugVisualizerCore` holds the templates, the checks ( `DebugVisualizerProblems` ), the generation and the all-or-none write, free of `ToolsAPI` ( tested in `TestDebugVisualizerWizardCoreDUnitX`, which also compiles every variant with dcc64 ).  The names the templates write are read from the templates themselves as the unit starts.
- `DebugVisualizerViews` is the wizard, built in code; `DebugVisualizerWizard` is the feature: the gallery item ( `TGalleryItem` in `Shared/IDE/GalleryItem.pas`, removed when the wizard is destroyed ), the Tools menu item, and opening what was written.

---

### Decirculariser (2026-10-19)

User guide: Users Guide.md, Decirculariser.

**Default:** ON.  Options page `Decirculariser` in the Code Analysis group; menu item in the Units group.  Sources: `Source/Decirculariser` (`Decirculariser.pas` plug-in host and persisted options, `DecirculariserCore.pas`, `FrmDecirculariser`, `FrmeOptionPageDecirculariser`, `IdeUnitSource.pas`).

#### Why groups, and why the small ones first

- **Groups, not cycles.** A group of mutually dependent units contains a huge number of distinct cycles, so listing them is useless.  The group is the honest answer to "these units are stuck together".
- **FRAGILE groups are listed first.** A cycle through `implementation` sections is legal Delphi and costs nothing.  The danger is a group held together by exactly ONE implementation-section use while the other direction is already an interface use: the day someone needs that type in the interface section, the build stops with `F2047 Circular unit reference`, with no warning beforehand.  A two-unit FRAGILE pair therefore outranks a large benign tangle.

#### The window

- **Top list:** one row per group - its risk (`FRAGILE`, `benign`, or `UNCOMPILABLE` when only part of a project was read), the number of units, the interface and implementation edges inside it ( a unit named in several conditional branches of one clause is one edge; the bottom list has each place ), and its members.
- **Bottom list:** the implementation-section edges of the selected group, cheapest to break first ( by verdict, then removable, then crossing names ), each with its verdict; the advice says when an entry must stay in the implementation because the other direction is an interface use ( F2047 ):

| Verdict | Meaning | Fix |
|---------|---------|-----|
| dead uses entry | Nothing of the target unit is referenced | `auto`, `by hand (start-up code)` or `by hand (see advice)` - see below |
| cannot tell | Only identifiers that several units declare are referenced (inherited form members, most often) | `by hand (start-up code)` or `by hand (see advice)`, never `auto`: a shared name can bind to another unit without an error, so a build proves little.  The advice adds the reasons of a dead entry that is not `auto` ( `Unseen` in `DescribeGroup` ) |
| extractable | A few identifiers cross the edge, named in the details | Move them to a shared leaf unit |
| collaboration | Many identifiers cross it | A design decision: an interface, an event or a registry |

- **Details:** the full advice for the selected edge and the identifiers that cross it.
- Double-click an edge (or right-click > **Open File**) to go to its uses entry.  **Copy report** puts a plain-text report on the clipboard.

#### Remove dead entries

Only rows marked `auto` can be removed: a dead uses entry to a unit with **no start-up code**. A unit with an `initialization` or `finalization` section, or a class constructor or destructor, is `by hand (start-up code)` instead: the entry may be what links that code in or what decides the order it runs in, and removing it still compiles, so nothing would tell you.

A dead entry is also `by hand (see advice)`, never `auto`, when a search for names cannot see what the entry is for (the Unused Unit Detector's rule, shared since 3.26.31):

- the target declares a class or record helper or an operator overload (called by member name, never by the unit's names), includes a file, links a resource or object file (`{$R}`, `{$L}`) other than its own form (`{$R *.dfm}`), has an `exports` clause, ends in an old-style `begin ... end.` block, or has an interface that could not be read to its end;
- the unit holding the entry includes a file after `interface` (its code is out of sight), or has a form that could not be read;
- the target has a form that could not be read: a form can point into a data module by its name alone (`DataSource = dmMain.dsOrders`), and only that form gives the name ( `FormNamedBy` );
- the target lists a unit with start-up code, itself or through another, and names nothing of it: the entry may be what links that code in ( `TUnitAnalyzer.EntryMayLinkStartUpCode` ).

**Inline expansion limit:** as in the Unused Unit Detector, an entry can be needed only so that an inline routine of another unit can expand.  Nothing names it, so it is reported dead, `auto` included; removing it then gives hint H2443.  Every advice to remove an entry, and the closing message, says so.

A name written with its unit ( `Beta.Run` ) is that unit's even when several units declare it, and an entry whose unit is named so is never dead ( `CrossingSymbols`, `QualifierNamesUnit` ).

A form's words count as references, as in the Unused Unit Detector: a data module linked to a form in the Object Inspector (`DataSource = DM.dsOrders`) is used even when the form's code never names it.  An attribute counts as its class, through `ExportIsMentioned` ( `UsesClauseManagerCore` ), the rule the Uses Clause Manager uses.  A dotted entry resolves on its full name only: `System.Types` is the RTL's unit, never a project unit called `Types`.

**Remove dead entries...** (button): before changing anything the project is analysed again from the current editor buffers, and only entries that are still dead are removed.  The editor is changed only where the uses clause changed, so breakpoints, bookmarks and folding elsewhere in the unit are kept.  Each removal deletes just that entry (its comma, any `in '...'` part, and its line when the line is left empty), and the only entry of a clause takes the whole `uses` clause with it.  An entry is refused, and reported, when the clause holds a compiler directive or a comment lies inside the text to be deleted.  A unit name that occurs more than once in the project is refused ("The project has more than one unit named ...").

The list belongs to the project that was scanned: `RemovalProblem` ( `DecirculariserCore.pas` ) compares its file with the active project's before the question and again after it, and a difference is refused with both names.

Each changed unit is shown ( `Editor.Show` ) and named in the closing message, and is left **modified in the editor and not saved**: compile to confirm, then save, or undo with Ctrl+Z.  A file that cannot be opened or written is reported and the others go on.

**Scanning:** the window works and Cancel Scan stops the scan at the next unit, both while the units are read ( `AddProjectUnits` ) and while they are analysed ( the callback of `TDecirculariser.Analyse` ).  The analysis makes one lexer for each unit and rewinds it ( `RestartLexer` ) for every reading but the exports scan, which stops at the implementation: measured on 2026-12-25 over 246 to 552 units, that takes 40 to 50% off its time.

#### Configuration options

- **Enabled**: master switch
- **Extractable threshold** (`FewSymbolsLimit`, the options page's "An edge is extractable at or below this many identifiers" box): at or below this many crossing identifiers an edge is `extractable` rather than `collaboration` (default 3)

#### Limits

- Only the project's own `.pas` units are analysed; the RTL, the VCL and units outside the project are not things you can restructure here.
- A unit-scope name is not applied: an entry `Rules` that the compiler resolves to a project unit `App.Rules` makes no edge, so such a cycle is not found (nothing is wrongly offered for removal).

---

### Dependency Viewer

User guide: Users Guide.md, Dependency Viewer.

**Default:** ON (the source sets `FEnabled` and `FRespectConditionals` to True).  Options page `Dependency Viewer` in the Code Analysis group; menu item in the Units group.

Sources: `Source/DependencyViewer` (`DependencyViewer.pas` plug-in host, `DependencyViewerCore.pas` scanner, impact analysis and layer rules, `FrmDependencyViewer`, `FrmLayerConfig`, `FrmeOptionPageDependencyViewer`); CSV fields are quoted by `Source/Shared/CsvFormat.pas`.  With Enabled off, the menu item says the feature is disabled.

#### Unit scope names

A uses entry that no scanned unit has as its name is looked for with each of the project's unit scope names in front ( `ProjectScopeNames`, `TDependencyScanner.AddScopeName` ), as the compiler does: with the scope name `App`, `uses Rules` means `App.Rules`.  The exact name comes first.  `Analyse` resolves the entries before anything else, so the tree, the depth, the impact, the circles, the layer check and the exports all see the unit.

#### Dependency depth

Only project units are scanned, so RTL and VCL units do not appear; the depth counts project units only.  A unit with no project dependencies is depth 0; otherwise depth is one more than the deepest unit it uses.  Every unit of a cycle shows the same depth: one more than the deepest unit the cycle uses outside itself (since 3.26.40).

Tree node text is `[(!) ][depth] UnitName`; `(!)` marks a unit in any cycle, expanded children carry `[interface]` or `[implementation]`.  Switching Uses / Used By or Show Depth only redraws the tree; the scan is not repeated.  The tree's **Open Unit** ( context menu, or Enter ) opens the selected unit, or says that a unit outside the project has no known file; a double-click is left to the tree, which expands the node.  The cycle highlight (bold red on `$CCCCFF`) is painted in the tree's custom-draw handler from the highlighted-unit list; the node text is never changed (an earlier `>>> <<<` marker approach corrupted captions and made auto-sizing measure the decorated text).  The tree panel is auto-sized to the longest unit name (capped at half the form width).

#### Circular reference detection

Circular references are reported once per strongly-connected group of units, not once per member (since 3.24.16).  Each entry shows the shortest cycle through the group (`UnitA -[I]-> UnitB -[impl]-> UnitA`) and `(group of N units)` when the group is larger than the chain.  Clicking an entry highlights every member of the group and selects the first unit in the tree; double-clicking opens the first unit of the chain.

Severity colouring of the "Circular References" label: 0 green, 1-9 normal, 10-99 orange (`$000080FF`), 100+ red.  Layer Violations label: 0 green, under 10 normal, 10-49 orange, 50+ red.

#### Impact Analysis

`AnalyzeImpact` returns the direct count (units naming the selected unit in a uses clause) and the transitive count (reverse-dependency closure, without the unit itself).  Risk level comes from the transitive count: 0 Safe ( no other unit uses it; the project file is not counted ) (green), 1-3 Low (`$0080FF80`), 4-10 Medium (`$0000A5FF`), 11+ High (red).  The panel labels are `Unit:`, `Direct dependents:`, `Total affected: N units` and `Risk:`.

#### Configuration options

- **Enabled**: master switch.
- **Respect conditional compilation**: when on (default), the scanner reads the project's conditional defines and evaluates `{$IFDEF}`, `{$IFNDEF}`, `{$IF}`, `{$ELSE}`, `{$ELSEIF}` and `{$ENDIF}` blocks; uses clauses inside inactive blocks are excluded from the analysis.

#### Conditional compilation support

With the option on, the scanner:

1. Reads the project defines of the active configuration and platform (e.g. `DEBUG`, `RELEASE`, `ShopAdmin`; `IdeUnitSource.ProjectActiveDefines`).
2. Evaluates the directives in the uses clauses:
   - `{$IFDEF X}` - includes if X is defined; `{$IFNDEF X}` - includes if X is NOT defined
   - `{$IF Defined(X)}`, `{$IF Defined(X) or Defined(Y)}`, `{$IF Defined(X) and Defined(Y)}`; grouping parentheses are judged too ( `DelphiPreproc.JudgeDefinedCondition`, shared with the Unreachable Code Detector ), with the compiler's own precedence and types ( `TConditionEvaluator`: `not` and the sign first, then `* / div mod and shl shr`, then `+ - or xor`, comparisons last )
   - `{$ELSE}`, `{$ELSEIF}`, `{$ENDIF}`
   - Since 3.24.16 it also knows the compiler's predefined symbols, follows in-unit `{$DEFINE}` / `{$UNDEF}`, `{$I}` include files and `(*$...*)` directives, binds `NOT` to its own term, includes a unit under an `{$IF}` or `{$ELSEIF}` expression it cannot judge ( and under the branches after it, up to one whose condition holds ), and counts both branches of `{$IFOPT}`.  A directive is its first word, so text after `{$ELSE}`, `{$ENDIF}` or the symbol of `{$IFDEF X}` is ignored; a `;` in an inactive branch does not end the clause.
3. Excludes inactive code from the analysis.

Benefit: removes false circular references caused by conditional code for other applications sharing the unit.  Switch it off to see every possible dependency regardless of the project's defines.

#### Export Circular References

CSV format: one row per group, with the header `Index,GroupUnitCount` followed by as many `Unit<n>,UsesType<n>` pairs as the longest chain needs.  A uses type is `interface` or `implementation` and says how the unit before it uses this one, so the first is empty; shorter rows are padded with empty fields.

```csv
Index,GroupUnitCount,Unit1,UsesType1,Unit2,UsesType2,Unit3,UsesType3
1,2,UnitA,,UnitB,interface,UnitA,implementation
```

TXT format:

```
Circular References Report
==========================

Total circular references found: 1

--- Circular Reference #1 (2 units) ---

  Group: UnitA, UnitB
  Chain: UnitA -[interface]-> UnitB -[implementation]-> UnitA

  Steps:
    1. UnitA uses UnitB (interface uses clause)
    2. UnitB uses UnitA (implementation uses clause)
```

#### Export Graph (Graphviz DOT)

Needs Graphviz's `dot.exe`, looked for in `C:\Program Files\Graphviz\bin`, `C:\Program Files (x86)\Graphviz\bin` and on the PATH (quoted PATH entries are cleaned).  The "Export Graph..." button is shown only when it is found, and the check is repeated each time the form is shown.  The `.dot` is written first, then `dot -Tpng` renders the PNG to a temporary file that replaces the `.png` only when it is complete ( `ReplaceFileAtomically` ) (a cancel button and a time limit, `RENDER_TIMEOUT_MS`, apply while rendering) and the PNG is opened.  `dot.exe` is started by `StartChildInJob`, so it ends with the IDE.  Node names are quoted and escaped.

Graph conventions: light green box = project unit (source found); light blue = unit read without a source file (rare: only project files are scanned, so RTL units are not drawn; the legend shows it only when one is drawn); red-bordered box = in a circular reference; solid blue edge = interface uses; dashed forestgreen edge = implementation uses.  A legend subgraph is included.

```
digraph Dependencies {
  rankdir=LR;
  "MainForm" [label="MainForm", fillcolor=lightgreen];
  "MainForm" -> "DataModule" [style=solid, color=blue];
  "DataModule" -> "Utils" [style=dashed, color=forestgreen];
}
```

#### Layer violation detection

A violation is reported when ALL hold: the source unit matches a layer pattern; the target unit matches a different layer pattern; the matrix box (From row, To column) is unchecked.  A unit matching the patterns of several layers belongs to the first of them in the list's order ( `TLayerConfig.GetLayerForUnit`; `dmManager` is Business in the default set, not DataAccess ); Add... appends, and the window cannot reorder.  Units matching no layer are ignored; dependencies inside one layer are always allowed.  Patterns use `*` and `?`, matching is case-insensitive.  The violation text is `Source (SourceLayer) -> Target (TargetLayer) [interface|implementation]`; double-clicking opens the source unit.  Violations are listed by source unit name and export to CSV or TXT.

Default configuration (`TLayerConfig.LoadDefaults`): UI (`*Frm`, `*Form`, `*Frame`, `Frm*`, `Form*`, `Frame*`), Business (`*Logic`, `*Service`, `*Manager`, `*Controller`), DataAccess (`*DM`, `*DataModule`, `*Data`, `*Repository`, `dm*`), Core (`*Utils`, `*Types`, `*Consts`, `*Common`, `*Helpers`); UI may use Business, DataAccess and Core, Business DataAccess and Core, DataAccess Core, Core nothing.  The Layer Configuration dialog's "Load Defaults" shows them without touching the configuration being edited; only OK stores them, Cancel leaves the viewer's rules as they were.  Layer names may not contain `=` or `,` (they are the file's field delimiters), may not start with `#` (a comment line there) and must be unique.  A new layer is allowed to the layers that could use every other one.

**Configuration storage:** `LayerConfig.txt` in `%APPDATA%\DDevExtensions`, persisted across IDE sessions.  Since 3.24.16 it is written atomically, rule matching is case-insensitive, a fully ticked row is stored as no rule line, rule lines for layers not under `[Layers]` are kept, and Defaults honours Cancel.  A file that cannot be read falls back to the defaults and the viewer says so; a save failure is reported, its temporary file removed, and the rules apply for the session; after a settings import (`SettingsSavesBlockedUntilRestart`) nothing is saved until the IDE restarts.

#### Strategies for fixing a cycle (advice carried in the documentation)

1. Move a uses entry from interface to implementation.
2. Extract shared types to a common unit (`UnitA -> SharedTypes <- UnitB`).
3. Depend on an interface declared in a separate unit that the other unit implements.
4. Pass the dependency as a parameter.
5. Use an event or callback.

Prioritise interface cycles (`-[I]->`), units appearing in many cycles and short cycles; implementation-only cycles are often acceptable.

---

### DFM Link Guard (New in 3.26.18)

User guide: Users Guide.md, DFM Link Guard.

**Default:** ON.  **Options:** `Tools > Options > Third Party > DDevExtensions > Forms > DFM Link Guard` ( one switch; also reachable through Tools > DDevExtensions > Options ).  Settings class `TDfmLinkGuardPlugin`, field `Active`.

#### What it catches

A save that writes the form without a link it had: `DataSource = dmMain.dsCustomers` disappears from the `.dfm`, the form still compiles, and the binding is gone the next time the program runs.  On 2025-10-16 one application's main form lost 11 such bindings; they were found and put back a year later.

What Delphi 13 does by itself ( tried live in the 64-bit IDE, 2026-12-22; the last row in the 32-bit IDE too ):

| The linked module | Delphi 13 |
|---|---|
| Closed, in an open project ( the active one or another of the group ) | Opens it by itself; the link is kept |
| Its unit file missing when the form is opened | Error; the form is not opened |
| Its unit file missing after the form was opened | The link is kept |
| In no open project | Asks "Do you wish to remove/redirect the links to another module?"; No refuses the save, Yes opens Link Redirection |
| **Open, but the component was renamed or removed on disk** | **Drops the link on the next save, without a word** |

The last row is what the guard adds ( 2026-12-22; until then it left that case out as deliberate ).

#### How it works

1. Before each save of a module with a `.dfm`, the guard reads the `.dfm` from disk.
2. After the save it reads it again and compares the two, component by component ( `gllDfmCompare` ).
3. A property whose value was `Module.Component`, and which was removed or is `nil` now ( written by an inherited form whose ancestor sets the property ), is a candidate when:
   - the component that held it is still in the form, under the same parent or another ( deleting a grid takes its links with it ); one under another parent is found by name, class and keyword through `TDfmComponentIndex`.  An `inherited` component whose only change was the link is not written at all any more: it counts as still there while its parent is ( `TDfmComparer.HandleMissing` ), and as gone with its frame,
   - the value appears fewer times in the new file than in the old ( a link moved to another property or component is not lost, but
     a grid that lost it is still reported while another grid keeps the same link ),
   and it is reported ( `LinkLossOf` ) when
   - the linked module's `.dfm` on disk no longer declares the component ( `llTargetGone` ), whether the module is open or not, or
   - the `.dfm` still declares it but the module is not open ( `llModuleNotLoaded` ).

   A link removed while its module is open and still has the component was removed on purpose ( cleared in the Object Inspector, say ).  The module is looked for among the open modules first, then among the modules of the open projects.
4. Each lost link is one line on the **DFM Link Guard** tab of the Messages pane ( group `DFM Link Guard`, through `IOTAMessageServices.AddToolMessage` ), naming the component, the property and the removed value.  Double-click opens the unit.  Message text: `FormatLostLinkMessage` in `DfmLinkGuardCore`.  The module registry ( `ModuleData` ) looks for new modules every three seconds and gives each its notifier; one it cannot watch is told to the user once for each kind of error.

#### Limits

- It warns; it never changes a file.
- Binary `.dfm` files are skipped.
- A component missing from an `inherited` module's `.dfm`, or named inside a frame ( `fraA.dsCustomers` ), is not reported as
  gone: it may come from the ancestor or the frame ( `LinkTargetOf` answers `ltUnknown` ).
- An open module with unsaved changes is newer than its `.dfm`, so a component missing from the file is not reported as gone.
- Two modules of one name in the group: the component is gone only when both lack it.
- An `inherited` component that is not in the new `.dfm` may also have been deleted from the ancestor form or frame: the file does not tell the two apart, so its link is reported then too, when the linked component is gone or its module is not open.  The same goes for one the ancestor moved to another parent while its link here was changed.  A link inside a collection of such a component is not reported, like one in any collection removed whole.
- A component deleted on purpose in the linked module is reported too, once for each form saved without it.
- A linked module that is in no open project cannot be found, so its lost links are not reported.  This includes a shared data
  module that the project reaches only through the search path or a library: the guard does not search the search path, so a
  link to such a module can still be lost silently.  Add the module to a project of the group to have it checked.
- Since 3.26.37 a link inside a collection item ( an `ActionClients` item's `Action = dmActions.actSave` ) is checked too, and
  reported as `ActionClients.Action`; a link moved from one item to another, or deleted with its item, is not a loss.
- A linked module's `.dfm` that cannot be read ( locked by a scanner or a sync tool, or not the text its byte-order mark says ) is skipped, and the other modules are still asked; a failure of the check itself is a line on the
  tab, never an error in the IDE's save.  The save notification never raises into the IDE: a failed pre-save read removes that module's snapshot and is reported as a line on the tab; a module that cannot be watched is written once to the debug output.

The decision is `Source\DfmLinkGuard\DfmLinkGuardCore.pas`, tested in `DDevExtUnitTests\TestDfmLinkGuardCoreDUnitX.pas`.

---

### DFM/PAS Consistency Checker (New in 3.4.1)

User guide: Users Guide.md, DFM/PAS Consistency Checker.

**Default:** ON

**Location:** Options > DDevExtensions > Forms > DFM/PAS Consistency

**Access:** Tools > DDevExtensions > Code Analysis > DFM/PAS Consistency...  ( `Source/DfmPasConsistency/DfmPasConsistency.pas`, menu group `mgCodeAnalysis` ; dialog `FrmDfmPasConsistency` ; rules `DfmPasConsistencyCore` ).  The window and its export use the shared base of the [Dead Code Detector](#dead-code-detector).  Settings: the `DfmPasConsistency` node of the settings file.

#### What It Detects

| Issue Type | Description |
|------------|-------------|
| Missing in PAS | Component exists in DFM but field is not declared in the form class |
| Missing in DFM | Field declared in PAS but no corresponding component in DFM (orphaned declaration) |
| Type Mismatch | Component exists in both but types differ |

**Note:** "Missing in DFM" detection intelligently filters out false positives:
- Collection types: TStringList, TList, TDictionary, TStack, TQueue
- Graphics objects: TBitmap, TIcon, TPicture, TBrush, TPen, TFont
- Stream types: TStream and descendants
- Thread types: TThread and descendants
- Utility types: TIniFile, TRegistry, JSON types, XML types
- State/activity types: TGridDrawState, TCloseAction, TShiftState, etc.
- Abstract base classes: TDataSet, TField, TComponent, TControl, TWinControl
- Method parameters: Correctly skips procedure/function parameter declarations
- Dataset fields that the unit assigns anywhere ( `Name := ...` ) or passes as an argument of their own ( it may be a `var` one ): made or looked up in code.  One it never sets is a leftover of the form, and reported; so is one that only another unit sets, which this check does not see.  Only the known kinds of `Data.DB` count, with any maker's prefix ( `CDatasetFieldKinds` ): another class ending in `Field` ( `TMapField` ) is never reported as missing in the form

A dataset field is compared for its type like any component, but never reported as "Missing in PAS": code can use `FieldByName`.

#### Input and passive controls

The filter classifies a component by its DFM type, or its PAS type when it is not in the form: input controls are the ones that typically need a PAS declaration because code reads or writes their values.  `DfmPasConsistencyCore.IsInputControl` goes by the upper-cased class name, in this order: a dataset field, or a name ending as a dialog, form, frame, data source, label, `TDBText` or navigator does ( `CPassiveEndings` ), is passive; a name ending as an input control does ( `CInputEndings`: `EDIT`, `MEMO`, `COMBOBOX`, `CHECKBOX`, `GRID`, `PICKER`, `NUMBERBOX` and so on, so `TwwDBEdit` and `TRzDBCheckBox` count whatever the maker's prefix ) is input; so is one holding a part in `CInputParts` ( the VCL's own input controls and buttons, and `LABELED`, so `TListViewEx` counts ), `THotKey`, and any other name starting with `TDB` or `TCX`.  Another maker's button ( `TLMDButton` ) is passive.  Everything else is passive ( `TLabel`, `TStaticText`, `TPanel`, `TGroupBox`, `TScrollBox`, `TBevel`, `TShape`, `TImage`, `TSplitter`, `TToolBar`, `TStatusBar`, `TMainMenu` ).  Filter modes: All, Input Controls, Passive Controls.  The issue-type names in the dialog read "Missing in PAS", "Missing in DFM" and "Type mismatch".

#### Comparison Rules (3.24.16)

Only the class named by the DFM's root object is compared, so other classes in the unit, inherited forms and frames, class methods, forward and `class of` declarations and comma-list fields no longer produce false differences.  Binary and UTF-16 DFMs are read, and an open form's unsaved designer changes are used.  Since 3.26.35 a unit-qualified field type ( `Vcl.StdCtrls.TButton` ) is read as its class, a deleted `TListBox`, `TListView` or `TStackPanel` is reported ( they were taken for lists and stacks ), a text value holding `= <` no longer hides the components after it, Copy and Export give both the DFM and the PAS file, the "could not be read" count stays in the summary when the filter changes, and a file that cannot be read or decoded, for whatever reason Windows or the file gives, is counted as unreadable instead of ending the scan.  A nested class's visibility sections end with it, a field escaped with `&` matches the form's plain name, and the results follow the form's lines, then the unit's.

#### Dialog Behavior

- **Non-modal**: The dialog stays open while you work in the IDE, allowing you to double-click items to navigate and fix issues without closing the checker
- **Clears on close**: Results are cleared when the dialog is closed; re-scan when you open it again
- **Singleton**: Clicking the menu item while the dialog is open brings it to front
- Export writes a CSV ( `Unit,Component,Issue,PAS Type,PAS Line,DFM Type,DFM Line,DFM File,PAS File` ); a corrupt binary form resource is counted as unreadable, not raised into the IDE.

#### Configuration Options

- **Enabled**: Master switch for the feature ( caption "Enable DFM/PAS Consistency Checker" ; `FEnabled`, default True ).  With it off, the menu item shows "DFM/PAS Consistency Checker is disabled. Enable it in DDevExtensions options."

---

### Disable Alpha-sort Class Completion

User guide: Users Guide.md, Extended IDE Settings.

**Default:** OFF.  32-bit IDE only: `Source/DSUFeatures/DisableAlphaSortClassCompletion.pas` patches the IDE's class-completion code by x86 byte signatures, so on the 64-bit IDE it is a no-op and its box is disabled.

---

### Disable Source Formatter Hotkey

**Mechanism:** `TDSUFeaturesConfig.SetDisableSourceFormatterHotkey` takes the shortcut off the IDE's two source formatter actions, `actFormatSource` ( Edit menu ) and `actFormatSource2` ( the editor's own menu ), on its data module `TFormatterActions`; the menu items follow their action, and switching the option off puts the shortcut back.  When the actions are not found, a line in the Messages view says so, but only as the user switches the option on: while the settings load at start-up it goes to the debug output, because the IDE may still make them.  Default OFF.  Before 4.0.3 it looked for an older IDE's `TogetherCommands` and did nothing.

User guide: Users Guide.md, Extended IDE Settings.

---

### Don't Break on Spawned Processes

**Mechanism:** `TDSUFeaturesConfig.SetDontBreakOnSpawnedProcesses` redirects `TProcess.stopOnFirstAddr`.  Default OFF, 32-bit IDE only.  This redirect, the editor tab action's and the one of Show All Inheritable Modules are made through `SwitchHook`: one that cannot be made writes a line to the Messages view.

User guide: Users Guide.md, Extended IDE Settings.

---

### Editor Tab Double-Click Action

**Setting:** `TDSUFeaturesConfig.EditorDblClickAction`, default Zoom, 32-bit IDE only.  `FindZoomModeOffset` finds the editor window's zoom field by matching the machine code of `TEditWindow.TabControlDblClick`; it looks once, and code it does not know is told in the Messages view.

User guide: Users Guide.md, Extended IDE Settings.

---

### Empty Event Handler Detector (New in 3.4.1)

User guide: Users Guide.md, Empty Event Handler Detector.

**Purpose:** Finds event handlers that have empty bodies (just begin/end with no code).

**Default:** ON

**Location:** Options > DDevExtensions > Code Analysis > Empty Event Handler

**Access:** Tools > DDevExtensions > Code Analysis > Empty Event Handler Detector...

Source: `Source/EmptyEventHandlerDetector` (`EmptyEventHandlerCore` analyser, `EmptyEventHandlerDetector` plugin with `AnalyzeUnit`, `FrmEmptyEventHandlerDetector` window, `FrmeOptionPageEmptyHandler` options page).  The window and its export use the shared base of the [Dead Code Detector](#dead-code-detector).

#### What It Detects

A method is reported when its body holds only `begin`, `end` and semicolons, and removing it changes nothing.  Since 4.4.11 that is decided in this order:

1. **Never:** a virtual, dynamic, override or message method; a method with a body in more than one `$IFDEF` branch; a method named by a form of the project that descends from another form or holds a frame ( `BorrowedHandlers`: it may belong to that other unit, which does not show it ).  A form outside the project is not seen.
2. **The form assigns it to an event** ( `TryReadFormText`; the form's own class only ): the event decides, whatever the method's name and parameters.  Every event it is assigned to must be one whose empty handler does nothing ( `cIdleEvents`: Click, Change, Create, KeyDown, MouseMove, Timer and so on; and every `Before...` / `After...` event ).  Not idle either: an `OnClick` beside an `Action` ( without it the action runs ), and an event in an inherited component or a frame ( without it the ancestor's handler runs ).
3. **No form assigns it:** its name must end in one of those events, it must take a `Sender`, and its class must not list an interface or be a form that descends from another one.

A cancelled scan, and one that met a form it could not read, has no results: that form may use any of them.  The summary says so and names the first three of the forms; all are in the debug output ( `LogUnreadFile` ).

Not in `cIdleEvents`, because an empty handler there has an effect: `Execute` and `Update` ( the action stays enabled ), `Select` ( the combo box no longer calls `OnChange` ), `DragOver` ( everything is accepted ), `GetText` ( the field shows nothing ), `Exception` ( the error is swallowed ).  Some events end like an idle one and are no such thing ( `HasEffectByBeingThere` ): `EditButtonClick` ( a DB grid with a handler does not open its own editor ), `DataStateChange` ( a list view with a handler takes the change as dealt with ), and `Show` and `Close` of a component whose class ends in `Dialog` ( `TOpenDialog.DoExecute` shows the old Windows dialog as soon as one is assigned ).  The form's own `OnShow` and `OnClose` are idle, whatever its class is called.  Of a method no form assigns, the name is asked: `OpenDialog1Show`.

A body that holds a comment or a compiler directive ( `// nothing to do`, `{$I ...}` ) is not empty: the comment says the handler is meant to be there, and an include holds its code.

#### Results

| Column | Description |
|--------|-------------|
| Unit | Source file name |
| Method | Name of the empty event handler |
| Line | Line number where the method is defined |
| File | Full path |

CSV columns: Unit, Method, Line, File.  Removing a handler fully means clearing the event in the Object Inspector (the DFM link) as well as deleting the method and its declaration.

#### Dialog Behavior

- **Non-modal**: stays open while you work in the IDE
- **Clears on close**: results are cleared when the dialog is closed
- **Singleton**: the menu item brings an open dialog to the front

#### Configuration Options

- **Enabled**: Master switch for the feature

#### False Positives

Intentional empty handlers: ones that deliberately do nothing to prevent default behaviour, placeholders for future implementation, and handlers used with visual inheritance.

---

### Enhanced Key Bindings

User guide: Users Guide.md, Key Bindings.

**Tab on part of a line:** with Indent Single Line off the selection is replaced, as the editor does by itself.  It follows the editor's Overwrite Blocks and Persistent Blocks options, and types what its tab options say ( 4.0.2 ).  With Persistent Blocks on, Tab and Shift+Tab act on the block only while the caret is on one of its rows, and so does Move Line/Block ( `KeybindingsCore.KeyActsOnBlock` ).  With CnPack loaded the line is indented instead, even with Keybindings switched off ( `DisabledFeatures` ), so that is CnPack's doing ( 64-bit IDE, 2026-12-17 ).

**Tab with nothing selected, 64-bit IDE** ( 4.0.2 ): the key is typed here, so `IOTACodeTemplateServices.AutoComplete` is asked first, or `for` + Tab would not expand its template.  Returning `krNextProc` instead makes that IDE drop every plain Tab ( tried live 2026-12-23 ).

**Defaults ( source, `TKeybindings.Init` ):** Active, Tab Indent, Extended Home, Move Line/Block and Find Declaration on Caret are on; Indent Single Line, Switched Extended Home and Extended Ctrl+Left/Right are off.  Section Toggle is OFF with both keys blank: when the feature first shipped it was on and silently shadowed the IDE's native Ctrl+Shift+Up/Down ( declaration to implementation body ), so it is now opt-in.  The Move keys default to Ctrl+Alt+Shift+Up/Down.  While Section Toggle or Move Line/Block is ticked and both its keys are blank it binds nothing, and the page shows a note below the boxes ( `ShowMissingShortCuts`; the rule is `ShortCutUses.LacksEveryShortCut` ).

**Move Line/Block at the end of a file** ( `MoveLineBlockText` ): a block that reaches the last line does not move up, and none moves down past the line before it: the IDE's writer puts its own line break there.

**What Move Line/Block rewrites:** only the one line beside the block, which is taken out and put in again on the block's other side ( `KeybindingsCore.PlanLineMove` ), in one undoable writer.  The block's own lines are only copied.  The line beside it is put in at the end of the line above its new place, as Enter does it, so that the IDE takes the breakpoints below along with their red dots.  `LineMoveBreakpoints` keeps the breakpoint of that line: it waits on a line without one while its own is taken out, and it corrects those of the block where the IDE does not ( a move at the first line of the file ).  Undoing the move can lose the breakpoint of the line beside the block.  Bookmarks are left to the IDE, which moves them only after the key press, by comparing the text, and drops one on the line it takes for new ( 64-bit IDE ) or leaves it on another line ( 32-bit IDE ); putting them right during the key press was tried live on 2027-01-02 and made it worse.

**Move Line/Block and folded code:** when the move would part a fold's heading from its hidden lines, or put a line among them, the fold is opened ( `IOTAElideActions.UnElideNearestBlock` ) and nothing is moved; the next press moves ( `KeybindingsCore.FoldRowInTheWay` ).  A fold that lies wholly inside the selected block is left closed and moves with it.  Which lines are hidden is asked of the editor control ( `CodeEditorEventsHub.HiddenLinesOf` ); in an IDE that does not export that method folds are not allowed for.

**Shortcut clashes ( 4.18.9, 4.18.10 ):** Options OK saves every page in turn, so the check is made once, after the last:
`DDevExtOptionsPages` notes every DDevExtensions shortcut before the first page is saved ( `TShortCutSaveCheck.BeforeSave` ) and
compares when no page has a frame left ( `Finish` ).  Each key that changed is checked against every other that is switched on; a
key used twice is named in one warning, and saved all the same.  A page never checks as it saves: it would see the old key of a
page saved after it.  Each feature registers its keys with `Source/Shared/ShortCutUses.pas` as it starts and takes
them out as it stops; a new feature with a shortcut does the same.

The page also edits the Structure View Collapse, Activate Project ( Activate, Switch, Switch back, Create preview ), Watch Property Groups and Visual Forms shortcuts; each is stored in its own feature's settings and is disabled on the page when `DisabledFeatures` switches that feature off.  A Watch Property Groups key must hold Ctrl or Alt, or be a function key ( `IsUsableShortCut` ), else it is not saved and the page says so.

#### 64-bit IDE Note

On the 64-bit IDE, when a bound key falls through unhandled, DDevExtensions applies its built-in Home/Tab fallback directly instead of chaining to another plugin's binding for the same key. The legacy next-binding probe (`GetNextBindingRec`) crashes the 64-bit IDE — its `TKeyBindingRec.Next` field is 32-bit and cannot hold an x64 pointer — so it is used on the 32-bit IDE only (since 3.21.10).  Move Line/Block on the 64-bit IDE uses only the documented `IOTAEditWriter` API: the replica `TEditWriter` cast ( fixed 32-bit field offsets ) and the `EdModes` changes are 32-bit only, so undo grouping and persistent-block restoration are degraded there.

---

### Export Options (New in 4.15.6)

User guide: Users Guide.md, Export Options.

**Credit:** The idea is XE Plus Pack's Export Options ( Jeremy North, JED Software ), which exported the IDE's own settings.  Re-scoped to DDevExtensions' own options; code written by Ian Branch and Claude Code.  The IDE's settings are Delphi's `migrationtool.exe`'s job.

`DisabledFeatures` name: `SettingsTransfer`.

#### What an export holds

| Part | File | When |
|---|---|---|
| Every feature's options | `DDevExtensions37.xml` | Always |
| The Dependency Viewer's layers | `LayerConfig.txt` | When it exists |
| The IDE Path Sorter's backup history | `LibraryPathBackups37.v2.xml`, or the older `LibraryPathBackups37.xml` while the first does not exist | When the tick box is set; always the normal profile's |

The export is a zip file with a `Manifest.json` ( format, DDevExtensions version, Delphi version, time, parts ).  The Path Compactor's record of the IDE variables it created is in the registry ( see Remove Unused ), so an export does not hold it and an import does not touch it: it names variables in this machine's IDE, which that feature alone may delete.  The three lists that builds up to 4.18.10 kept in the settings file are left out of an export, and an import keeps this machine's own.

#### Importing ( rules the code keeps )

- Every other Delphi IDE must be closed: the import is refused while one runs, since it would write its own settings back.
- Every part of the file is taken out and checked before anything is written; the backup history too since 4.4.14 ( `CheckBackupHistory` ): a damaged one stops the import.
- The settings in use are then saved as an export of their own, in `%APPDATA%\DDevExtensions\Backups\Before import <date>.zip`.  Importing that file, with the backup history tick box set, undoes the import.  When the settings in use cannot be read, or there is no settings file, the files there are are copied as they are to a `Before import <date>` folder instead, so an import also repairs damaged settings; `KeptSettingsText` tells the two apart by whether the folder holds the settings file.
- An export without a layer configuration removes this machine's ( the export would have held one ); the question before the import says so.
- The settings document goes in first; saves are blocked and `Imported` is set only once it is in place, so an import refused before that leaves the session as it was ( 4.0.2 ).
- Until Delphi restarts DDevExtensions saves no settings ( the options, the layer configuration, the Library Path backup history ), so nothing it still holds in memory writes older values over them; a change made in that time is not kept, and the layer configuration and IDE Path Sorter say so.
- Only another IDE of the same Delphi version stops an import: another version keeps its own settings.

#### Requirements

Delphi 13 or later ( V4 ), in the 32-bit and 64-bit IDE alike.  Live-tested 2026-12-15: export, import with its backup, no settings written until the restart, the imported option in use after it, and undo by importing the backup.

---

### External Mod Monitor

User guide: Users Guide.md, External Mod Monitor.

**Default:** ON

**Location:** Options > DDevExtensions > Files > External Mod Monitor ( `Source/ExternalModMonitor/` ).

**Credit:** The idea comes from [VSoft.ExternalModDetector](https://github.com/VSoftTechnologies/VSoft.ExternalModDetector) by VSoft Technologies (Apache 2.0 licence).  This is an independent implementation; no VSoft source is included.

#### How It Works

When a project is opened, the monitor begins watching its directory using the Windows `ReadDirectoryChangesW` API on a background thread. When a monitored file is modified externally (e.g., by an AI assistant, version control operation, or another editor), the change is detected and the file is silently refreshed in the IDE via `IOTAModule.Refresh`.

Since 3.24.16 it watches the folder of every unit in the open projects, not only the project folder (each folder once, however many projects share it), and stops watching one when no unit of the project is in it any more, through an I/O completion port, so there is no limit of 62 folders.  It re-syncs with the open projects every 5 seconds ( the module list itself, `Source/Shared/IDE/ModuleData.pas`, looks for new modules every 3 seconds ), which also attaches save tracking to modules opened since; counts saves made by rename or delete-and-recreate; notices `.dfm`-only changes; and ignores the IDE's own saves.  Since 3.26.27 an IDE save is recognised by the file's write time, not by a two-second window, so another program's write straight after a save is still picked up (on a network share, which can report a cached write time, the save is trusted for ten seconds).  Switching the monitor off drops the changes waiting to be refreshed.  The 64-bit IDE behaves the same since 2026-12-13, when the IDE notifier was registered there again.

The watcher ( `Source/Shared/FileWatcher.pas` ) watches local and network folders on separate threads, so a share that does not answer does not delay local changes.  It tries a missing or failed folder again every 2 seconds, less often when opening it is slow, or when it opens but its changes cannot be read ( `ReadRetryDelay`: 4 seconds, doubled up to 5 minutes ), and then treats its open files as changed.  The queue of held changes is `ExternalModMonitorCore` ( tested ).

#### Options

Configuration ( `TExternalModMonitorConfig` ), defaults from `Init`:

- **Active** ( True ): Enable or disable the monitor. Turn off if Embarcadero fixes the IDE's own detection.
- **Debounce interval (ms)** ( 200 ): Time to wait after the last detected change before refreshing. Prevents reload storms during batch operations like `git checkout`.  The options page accepts 50 or more and refuses a number out of range.
- **Monitored extensions** ( `.pas;.inc;.dfm;.dpr;.dproj;.dpk` ): Semicolon-separated list of file extensions to monitor.  `ParseExtensionList` takes `.pas`, `pas` and `*.pas` as the same; the page refuses a list with no usable part ( 4.4.11: an extension without its dot matched nothing, silently ), and since 2026-12-25 one with any part that cannot be used, which it names.  Since 3.26.27 a change applies when the options are saved; before, it needed an IDE restart.  ( The options frame's design-time text omits `.dpr`; the stored default includes it. )
- **Show notification on refresh** (New in 3.13.4) ( True ): a Windows balloon notification lists the filenames that were refreshed, up to 5 filenames with a summary for additional files.
- **Load grace period (ms)** (New in 3.13.5) ( 3000 ): Time to hold file changes after a project is opened.  Prevents spurious notifications caused by the IDE normalising `.dproj` files during project group loading. Minimum 500ms.

#### Safety Features

- **Open dialogs** ( 4.0.2 ): while `Application.ModalLevel` is above 0 or the IDE's main window is disabled, `HandleDebounceTimer` only sets the timer again; a reload would replace the module the dialog works on.
- **Unsaved changes protected**: Files with unsaved editor changes are never silently overwritten.  Since 3.24.16 every module editor is checked (form designer and project included), not only source editors.  Since 3.26.27 a project with unsaved Project Options is not refreshed either: no editor reports those as modified, so a `.dproj` written by a command-line build (a new build number) reloaded the project and lost them.  A refresh held back for unsaved changes is reported in the Messages view.
- **Deleted files** ( 2026-12-25 ): the watcher reports removals and the old name of a rename too.  `HandleDebounceTimer` does not refresh a file that is not there; it notes it ( `TExternalChangeQueue.NoteMissing` ), and a project scan at least 3 seconds later names it in the Messages view if it is still missing and still open ( `ReportDeletedFiles` ).  A `git checkout` that deletes and rewrites a file is reloaded as before.  A file deleted within ten seconds of an IDE save keeps the record of that save ( `TIdeSavedFile.Judge` ), and one missing when its forced reload was due keeps the mark, so the version that comes back is loaded.  An IDE fault while one file is looked up is named in the Messages view and does not stop the others.
- **When the IDE cannot say** whether a module has unsaved changes ( `ReasonNotToReload` ), the file is not reloaded and the message gives the error, not "unsaved changes".
- **Compile suppression**: During a compile, changes to project files (`.dproj`, `.dpr`, `.dpk`, `.groupproj`), which the build itself may write, are only reported in the Messages view ( `NoteInMessages` ).  Since 3.26.27 changes to other files are held and refreshed when the compile ends; before, they were dropped and the editor kept the old text.  Both IDEs, since the IDE notifier was registered on the 64-bit IDE again on 2026-12-13.  The changes are released by the end of the build ( `TBuildWatch`, an `IOTACompileNotifier` ).  A compile that `BeforeCompile` announced and that never started, because another plug-in cancelled it, is given up at the second five-second scan in a row that finds no build and no open dialog ( `TExternalChangeQueue.GiveUpCompile` ).
- **Project load grace period**: changes arriving within the grace period are held in `ExternalModMonitorCore` until it ends; then source files are reloaded and project files, which the IDE may be tidying itself, are only named in the Messages view.
- **Reference counting**: Multiple open projects sharing the same directory only create one watch.
- **A project being closed** is only marked at `ofnFileClosing`, because the close can be refused; a scan 100 ms later stops watching it once it is closed.

#### Can Be Disabled Via

- Options checkbox (persisted in configuration XML)
- Environment variable: `DDevExtensions.DisabledFeatures=ExternalModMonitor`

---

### File Actions (New in 4.7.4)

User guide: Users Guide.md, File Actions.

**Credit:** The idea is XE Plus Pack's File Actions add-in ( Jeremy North, JED Software ); code written by Ian Branch and Claude Code, first for Plus Pack ( Dave Nottage, Delphi Worlds ), as `PP.AddIn.FileActions`, `PP.FileActions`, `PP.FileActionsShell`, `PP.NTAAddInOptions.FileActions`.  Copy File To is XE Plus Pack's command that Plus Pack left out: re-implemented here from its behaviour, no code taken.

**Default:** ON.  No shortcuts.

**Location:** `DisabledFeatures` name: `FileActions`.  Placement as built: Project Manager right-click ( a File Actions submenu after Copy File Path; a file gets Copy File To, Command Line Here, Open With, Open in Notepad, Delete File, Read Only, Execute and Execute as Admin; a project Copy File To, Command Line Here, Open With, Open in Notepad and Read Only ( Delete File, Execute and Execute as Admin shown greyed ); a folder Command Line Here; Copy Filename, Copy File Path and Open Containing Folder are left out, as Delphi 13 has Copy File Path > and Show in Explorer there already ); the editor tab's local menu ( after the IDE's Module items, without Delphi 13's own Copy File Path >, Show in Explorer and Read Only ); a top-level File Actions menu after Component ( XE Plus Pack's place ) and Tools > DDevExtensions > Files > File Actions ( all eleven commands for the file the editor shows, then File Actions Options... ).  Page: Files > File Actions.  Command captions: `cCaptions` in `FileActionsCore`; a caption that names the file shortens a long name in the middle to the page's name length.  A command is greyed when it cannot act ( a gone file, a folder, a project file for Delete ).

Settings: associated extensions ( default `.pas;.dfm;.dcu` ; read by External Mod Monitor's `ParseExtensionList`, so `*.pas`, commas and spaces are understood; the page refuses a list with a part that cannot be used, a project extension included, and names it; empty means the chosen file only ) and file name length in menu captions ( 10 to 120, default 30; the box's typed text is saved, kept within the range ).

#### Copy File To

- Copies the file **as saved on disk**: when the editor holds changes, Save First asks whether to save them first ( see Save First ).
- Picking the file's own folder is refused: the copy would be the file itself.
- A unit's `.dfm` is copied with it ( `CopyToFiles` ).  A file already there is **never overwritten silently**: one question names each, No the default.  Every file is first copied beside its target under a temporary name, then put in place, the form first and the unit last ( `CopyFilesToTargets` ); a file that appeared after the question makes the copy fail.  If the unit is refused after its form went in, the form is taken out again or the older one put back.
- A target open with changes not saved ( unsaved Project Options count, `IDEModules.IsModuleModified` ) is refused; an open one is reloaded afterwards ( `IDEModules.RefreshOpenFiles` ).
- After the copy, a question offers to open the copy in the IDE.

#### Delete File

- **Associates** ( default `.pas;.dfm;.dcu` ): the files of the same name with those extensions are offered with the chosen one, but only when the chosen file is a unit's source ( `.pas`; `.dpr` and `.dpk` count too, but Delete File refuses project files ).  A `.dfm` or `.dcu` chosen is deleted alone.  A `.dcu` is looked for beside the file and in the unit output folder of **every platform and configuration** of each project in the group that holds the file ( `DCC_DcuOutput`, as the IDE holds it now, macros expanded; Base left out ).  A project's own files ( `.dpr`, `.dpk`, `.dproj`, `.groupproj` ) are never associates, and a project file is never deleted.
- **To the Recycle Bin only, and only from a fixed drive** ( `IFileOperation` with `FOF_ALLOWUNDO`, `FOFX_RECYCLEONDELETE`, `FOF_NOCONFIRMATION`, `FOF_SILENT` and `FOF_WANTNUKEWARNING` ).  Every file is checked first: one that is not on a fixed drive ( `GetDriveType` of its volume root is not `DRIVE_FIXED`: a network share, a mapped network drive, a removable drive, a CD ), or on a drive with no Recycle Bin, stops the whole delete before anything changes; on a share the shell would delete for good and report success.  Two backstops remain for a file the shell still cannot recycle: `FOF_WANTNUKEWARNING` makes Windows warn before any permanent delete, and a progress sink cancels such a deletion.
- **Recycled first, the IDE changed after**: the files are recycled, then a module is closed only when its own ( primary ) file went, so a module whose `.pas` is still on disk stays open; the chosen file is then taken out of each project holding it.  A project that refuses ( or left the group meanwhile ) does not stop the others: every refusal is listed at the end.  A file the shell kept ( open in another program ) is reported with the shell's `HRESULT`, and its editor and project entry stay.  When anything was refused, the message lists every file: still on disk, in the Recycle Bin, closed, still open, and the projects the chosen one was and was not taken out of.
- The projects are found again by file name after the confirmation: nothing holds an IDE project or module across a dialog.

#### Read Only

On a project node ( or a `.dproj`, `.groupproj`, `.dpr` or `.dpk`: `SwitchesAttributeOnly` ) only the attribute is switched: the project module is never saved or reloaded.  The IDE's module for a `.dpr` is the project, and a reload loses Project Options not yet saved ( 4.4.9 Beta ); an open source editor is locked or unlocked through `IOTAEditBuffer.IsReadOnly` instead ( `IDEModules.SetOpenEditorReadOnly` ).  For any other file it switches the attribute without losing the editor's changes, the module looked up again after each step that can show a dialog: a writable file with changes is saved first, then made read-only; a read-only file with changes is made writable, then saved; an open file is reloaded last.  For a `.dfm` the module is its unit's ( `IDEModules.FindOpenModule` ), here and in Save First.  A save Delphi refuses stops it, with a message saying where the changes are.

#### Save First

Copy File To, Open With, Open in Notepad, Execute and Execute as Admin use the file as it is on disk.  When the file is open with changes not saved, a question asks "Save Unit1.pas first?" ( the file's name ): **Yes** ( the default ) saves and goes on with the saved file, **No** goes on with the file on disk as it is, **Cancel** stops.

#### Execute, Command Line Here and Open With

The program is started with `ShellExecuteEx` and is **not** tied to the IDE: no kill-on-close job, unlike the Console rule for processes a feature runs itself.  These are the user's programs and are meant to outlive the IDE.  Saying No to the UAC prompt of Execute as Admin, or closing Open With without a choice, is not an error.  A batch file run as Admin goes through the command processor ( `cmd.exe /c "pushd "<folder>" && "<file>" & popd"` ), because `batfile` may have no `runas` verb and an elevated `cmd.exe` may start in `System32`; `pushd` reaches a network folder too.  `cmd` expands `%NAME%` inside quotes as well and a command line cannot escape it, so since 4.4.14 a batch file with more than one percent sign in its path is refused ( `EFileActionsError` ).  Command Line Here on a UNC folder ( `\\server\share\...` ): `cmd.exe` cannot use a UNC folder as its current folder, so it says so and starts in its default folder ( the Windows folder ).  `pushd` would reach the share, but leaves a drive letter mapped after the prompt is closed, so it is not used: map the share to a drive letter and use that folder instead.  A drive's root folder is kept as `C:\`, never `C:` ( which would be that drive's current folder ).  Command Line Here uses `ComSpec`, else `cmd.exe`.

#### Errors

What the disk, the shell or another program refuses is reported in a message box by class: `EOSError` ( with the Windows error number ), `EInOutError`, `EOleSysError` ( with the `HRESULT` ), a clipboard held by another program, and File Actions' own refusals.  Anything else is a defect and reaches the IDE.

#### For a Developer

- `FileActionsCore` holds every rule and is free of `ToolsAPI` ( tested in `TestFileActionsCoreDUnitX` ); `FileActionsShell` makes the Windows calls behind `IFileActionsShell` ( a recorder takes its place in the tests ); `FileActionsMenuAction` is the action behind one command of the main, Tools and editor menus ( tested in `TestFileActionsMenuActionDUnitX` ), which never keeps the command in `Tag`: Delphi writes the cursor's line there for the editor's local menu ( 4.1.5 ); `FileActions` is the IDE side; `FrmeOptionPageFileActions` the page.
- When the IDE has no Component menu ( or no services to add a main menu with ), only the top-level File Actions menu is left out, with a note in the Messages view naming which; the Project Manager, editor tab and Tools menus still work.
- Everything registered is removed when the feature is destroyed at wizard shutdown: the Project Manager notifier by its index ( `TIndexedLifetime`, released with `ReleaseAndNil`, never a swallowed failure ), the editor local menu's action list, both menus and their actions.  The notifier is detached first, so a menu item the IDE still holds does nothing.
- Reload Files' Show in Explorer now uses `FileActionsShell` and `OpenContainingFolderCommand` ( the Overlaps rule: one way to open Explorer at a file ).

---

### File Cleaner

User guide: Users Guide.md, File Cleaner.

**Default:** ON

**Location:** Options > DDevExtensions > Files > File Cleaner ( `Source/FileCleaner/FrmeOptionPageFileCleaner.pas`, class `TFileCleaner` ).

#### Files Removed

Defaults from `TFileCleaner.Init`: `Active` True, `DeleteDdp` False, `RemoveEmptyHistory` True, `RemoveEmptyModel` False.

- `.ddp` files ( off by default ), to the Recycle Bin since 4.4.14 ( `RecycleLeftover` in `FileActionsCore.pas` ); one that cannot go there stays, and the reason goes to the Messages view, once a session
- Empty `Model` folders (off by default since 3.24.16: an empty Model folder is usually deliberate; modules not yet saved to disk are skipped.  The option exists for Together's "Model"/"Modell" folders, which current IDEs no longer make. )
- Empty `__history` folders.  An empty folder Windows refuses to remove is named in the Messages view with the reason, once a session ( `RemoveEmptyFolder` in `FileActionsCore.pas` )

Only the folder of the saved `.pas`, `.dfm`, `.dproj`, `.dpr` or `.dpk` file is looked at.

A folder that is a junction or symbolic link is never removed (since 3.26.40): removing one removes the link even when its target holds files.

---

### Find Unit / Use Unit Replacement Dialog

User guide: Users Guide.md, Find Unit / Use Unit Replacement Dialog.

**Default:** ON

**Access:** File > Use Unit, and Search > "Find Unit-File..." ( after Go to Address, `IDEMenuHandler.pas` ) with the Find Unit hotkey, which is unset until the user chooses one, and is bound in the code editor as well ( `TEditorShortCut` ).

**Platform:** both IDEs; the 64-bit one since 4.5.17 Beta.

**Beside CnPack:** CnPack's project wizard takes the same command, so with CnPack loaded File > Use Unit opens CnPack's dialog although `ReplaceUseUnit` is on ( seen in the 32-bit IDE, 2026-12-17 ).  That is left as it is; nothing here works round it.  Starting the IDE with `-nocn` leaves CnPack out and ours opens, and since 4.18.14 that start is safe beside LMD DialogPack too ( see Tools menu guard ).

**How it hooks the IDE:** `Source/UnitSelector/FrmeOptionPageUnitSelector.pas` redirects `TDelphiCommands.FileUseUnitCommandExecute` in `delphicoreide` through `InstallFullReplaceHook` while `ReplaceUseUnit` is on ( default True ), and falls back to the IDE's own command for a non-Delphi personality, and when `TFormFileSelector.TryUseUnits` returns False: `PrepareEditor` found no .pas unit, or a parse error ( a directive error, an include file not found ), so units cannot be added safely.  That is decided before any window shows.  It calls that command between `SuspendFullReplaceHook` and `ResumeFullReplaceHook`, which put the original code back for the length of the call: there is no trampoline on Win64.  The Find Unit hotkey ( `FindUseUnitHotKey`, default none ) is applied to the Search menu action by `TIDEMenuHandler`; the page refuses a key that would run while typing ( `AcceptedShortCut` ), and a stored one is loaded as none.  Settings are stored in the `UnitSelector` node.  When the command is not in `delphicoreide` or cannot be patched ( `InstallUseUnitHook` ), the option keeps its value and one note in the Messages view says why: after the stored options are loaded, or when the option is switched on ( `ReportUseUnitProblem` ).

**The edits** are planned by `Source/FileSelector/UseUnitCore.pas` ( RTL only, tested ), which adds new units before the clause's `;`.  `TUsesClauseRefactorer.PlanMoves` does a move into an existing implementation clause whole ( the unit goes first ); for any other move it takes the unit out of its old clause.  A unit listed without its scope is found through the project's `DCC_Namespace`.  It refuses a clause or unit that depends on a directive or comes from an include file.  `UsesChangeProblem` ( `UsesClauseManagerCore.pas` ) then checks the result under every combination of the conditions round the clauses, as it does for the Uses Clause Manager and the Decirculariser.  A read-only unit is refused first ( 4.0.2 ).

**The list:** `GetFilenames` takes the active project's files, then the `.pas` and `.dcu` files of its folder, its search path and the IDE library path; the browsing path and the group's packages only give the source of a compiled unit.  `ListViewCustomDrawItem` draws a unit open in the IDE blue, one in the interface uses bold, and one in the implementation uses bold and underlined.  The filter's words are alternatives ( `FilterListViewData` ).  The folder filter ( `LastFilterDir` ) and the column filter are stored with the window's layout in the `FileSelector` node.  Only `.pas` and `.dcu` files ( `IsUnitFile` ) take a unit's name in the look-up tables of `GetFilenames`; the project's other files are listed but hide no unit of the same name.

**The icons** ( 4.0.2 ): `FormResourceTypeOf` ( `UseUnitCore.pas` ) tells a form, frame or data module from the unit's text.  Units open in the IDE are read on the main thread before the dialog shows ( `ClassifyOpenUnits` ); the worker thread reads files only and never touches the Tools API.

---

### Focus Editor

User guide: Users Guide.md, Small automatic helpers.

**Default:** always on.  `Source/Editor/FocusEditor.pas` hooks `TDesktopStates.LoadDesktop` and focuses the first visible `TEditWindow`'s `Editor` after the desktop has loaded.  `HookFunction` installs nothing on Win64, so it is inactive on the 64-bit IDE.  `DisabledFeatures` name: `FocusEditor`.

---

### Force Close the IDE ( Ctrl + close )

User guide: Users Guide.md, Extended IDE Settings.

**Default:** Always on in the 32-bit IDE; not available in the 64-bit IDE.  No option; `DDevExtensions.DisabledFeatures=DSUFeatures` turns it off.

The close itself is the IDE's own: since 3.26.25 the hook calls the IDE's `TCustomForm.Close` and adds only the two cases in the user guide ( it used to replace `Close` for every form with a copy of it ).  The hook is a chain-back redirect of `TCustomForm.Close` ( `HookedTCustomFormClose` ); `RedirectOrgCall` hooks nothing on Win64, which is why the feature is 32-bit only.  Ctrl is read with `KeyboardStateToShiftState`; the kill is `TerminateProcess` on the IDE's own process, after the pending messages are processed and only when `Application.Terminated` turned True.  The exception prompt is `sConfirmCloseAllAndKillException` ( English, German and French texts ).

---

### Form Mouse Scroll (New in 4.3.3)

User guide: Users Guide.md, Form Mouse Scroll.

**Credit:** The idea is XE Plus Pack's Mouse Scroll Form Designer ( Jeremy North, JED Software ), re-implemented; no source from it is included.  Code written by Ian Branch and Claude Code, first for Plus Pack ( Dave Nottage, Delphi Worlds ), as `PP.AddIn.FormMouseScroll` and `PP.FormWheelScroll`.

**Default:** ON

**Location:** `DisabledFeatures` name: `FormMouseScroll`.  Options page Forms > Form Mouse Scroll ( box `cbxActive` ).

#### How It Works

- `Source/FormMouseScroll/FormMouseScroll.pas` installs a `WH_GETMESSAGE` hook on the IDE's main thread while the feature is on.  A `WM_MOUSEWHEEL` or `WM_MOUSEHWHEEL` taken from the queue for a window inside a form designer ( the IDE-private `TFormContainerForm` that hosts the designed form, found by class name through the window's parents ) scrolls that container and becomes `WM_NULL`, so the designed control never sees it.  Every other window's wheel is left alone.
- Only a message being removed from the queue is acted on ( a peek would scroll the same notch twice ).  An exception in the hook is reported through `Application.HandleException` and never unwinds into user32.
- One notch ( 120 ) scrolls 32 pixels, XE Plus Pack's figure.  A high-resolution wheel or touch pad sends smaller deltas; what is too small to make a pixel is kept for the next one, per axis, and dropped when the wheel moves to another designer.
- The hook is removed when the tick box is cleared and when the feature is destroyed at wizard shutdown, the hook before its scroller; a refusal from Windows is raised, never swallowed.
- The rules are in `Source/FormMouseScroll/FormWheelScroll.pas`, free of the IDE and tested ( `TestFormWheelScrollDUnitX` ).  Stored in the `FormMouseScroll` node of DDevExtensions' XML settings ( `Active` ).

---

### IDE Path Compactor (New in 3.22.11)

User guide: Users Guide.md, IDE Path Compactor.

**Purpose:** shortens the IDE's library path strings, rather than reordering them.  Companion to the IDE Path Sorter.

**Default:** ON.  **Location:** Tools > IDE Path Compactor... ( below IDE Path Sorter... ).

#### Two different limits

The tool reports **two** lengths before and after, because two separate limits exist and they are fixed by different means:

| Limit | Measured on | Macros help? |
|---|---|---|
| **Stored length** - the IDE's "path too long" warning | the raw registry string, macros unexpanded | **Yes** |
| **Expanded length** - the `dcc32`/`dcc64` command line | the fully expanded string | **No** |

If you are hitting the compiler command-line limit, macro substitution will not help you - it shortens only the stored string. Both columns are still reported so that limit is visible rather than guessed.

#### What it does

**Macro substitution.** Finds directory prefixes repeated across entries and proposes `$(NAME)` variables for them. Saving is scored against the **stored** text each entry actually holds, so an entry already written as `$(BDS)\source\rtl` is left alone instead of being re-expressed - and made longer - under a new variable. Where a candidate prefix equals an existing macro's value, that macro is reused rather than a duplicate invented.

**A variable never replaces another variable** ( 4.6.18 Beta, `MatchCandidates` ).  A new one is defined with a fixed folder, and one an earlier run made is as fixed, so `$(LIBROOT)\Packages\Vendor\X` written as `$(VENDOR)\X` would no longer move with `LIBROOT`, nor a `$(BDS)\...` entry with the next RAD Studio.  An entry whose replaced part holds a `$(NAME)` is therefore left as it is; it neither votes for a variable ( `Occurrences`, `MinOccurrences` ) nor counts in its saving.

The proposals do not depend on the current directory: `NormalisePath` leaves a path that is not absolute as it is, a bare drive such as `D:` included ( 4.6.18 Beta ).  `GetFullPath` gave the current directory for it, and a macro such as `$(SystemDrive)` could be taken for that folder.

**Cleanup.** Reports, and optionally removes, three classes of entry.

#### Cleanup is conservative by design

All three removals are **opt-in and unticked by default**:

- **Remove duplicate entries** - compares expanded, normalised paths case-insensitively, within one path set only. The Path Sorter marks duplicates by the same rule ( `PathCompactorCore.PathIdentity`, 4.18.9 ).
- **Remove entries whose directory is missing** - platform-conditional folders are legitimately absent, and a folder on a disconnected share is not dead.  Since 3.26.27 it never removes Package DCP Output, Package DPL Output or HPP Output Directory: each names one folder the compiler creates, so a missing one is normal, and removing it wrote the setting back empty.
- **Remove entries whose macro is undefined (dead)** - the macro resolves nowhere at all.  Every property of `environment.proj` and `EnvOptions.proj` counts as defined, as do `ProductVersion` and `BDSPLATFORMSDKSDIR`; while one of the files is there but unreadable or incomplete, nothing is dead ( `cAnyMacroName` ).

Two safeguards apply to every removal:

1. **Re-verification immediately before writing.** The variables are read again ( `TPathCompactorAnalysis.OutdatedBy` ): when an entry now expands or classifies differently, or a proposed name or a reused value no longer stands, Apply is refused.  The disc is probed again for each entry marked missing ( `RevalidateDrops` ), and one that is there again is kept; you are told how many.
2. **An explicit list before deletion.** Every entry to be removed is shown with its reason, and nothing is deleted until you confirm.

#### Divergent macros are never removed

RAD Studio keeps **two** independent user-variable lists - `Environment Variables` for the 32-bit IDE and `Environment Variables x64` for the 64-bit one - while the `Library\<Platform>` keys those macros resolve are shared between both IDEs.

A macro that this IDE cannot resolve but the other one can is therefore **not dead**: the entry still works in the other IDE. Such entries are reported as **divergent** and are never removed. The correct repair is to define the variable in both lists, which is what Apply does for every variable the Compactor creates.

Since 3.26.27 a macro is also divergent when both lists define it with **different values** (or only this IDE's list defines it), and so are `$(ProgramFiles)`, `$(CommonProgramFiles)`, `$(BDSBIN)` and the `PROCESSOR_ARCHITECTURE` variables, which Windows sets differently for a 32-bit and a 64-bit process, and any variable whose value uses one of these.  An entry using any of them is left exactly as it is: never removed, never counted as a duplicate and never rewritten, because this IDE's value says nothing about where it points in the other IDE.  Before, `$(X)\Lib` and a literal path to the same folder here counted as duplicates, and removing one could break the other IDE.

**Opaque entries ( since 4.18.11 ).** `PLATFORM`, `CONFIG` and `LANGDIR` are never resolved from a variable; an entry that reaches one, directly or through a variable, is opaque: never removed, rewritten or counted as a duplicate.  So is one that uses a name that exists without a value here.  The user, common, projects and catalogue folders come from the IDE's process environment, then `environment.proj` ( `IdeFolders.pas` ).  A Windows variable that only this session has, or whose stored value is not the one this process has, is left out of the macro table ( `BuildMacroTable`, 4.6.18 Beta ), so an entry using it is opaque too: its folder is another one, or none, once the IDE is started again.  The Path Sorter reads the same table and marks such an entry neither duplicate nor invalid by its folder.

#### Backup and rollback

Every affected value is backed up before anything is written, into the **same history file the IDE Path Sorter uses** (`LibraryPathBackups<DelphiVersion>.v2.xml` since 3.24.16) - so one Restore list covers both tools.  "Before compaction" backups are never trimmed from it; those of one compaction share a description, to the second, by which the Path Sorter restores them together ( BackupsOfCompaction ).  Nothing is written until Apply.

Apply is refused while the IDE's own Tools > Options dialog ( class `TDefaultEnvironmentDialog`, `IsIdeOptionsDialogClass` ) is open: that page holds its own in-memory copy of the library path and would write it back over your changes when committed.

An IDE restart is required after Apply. The running IDE captured its environment block at launch and will not see new variables until it restarts.

**Reused Windows variables** ( 4.0.2 ): `BuildReusableNames` offers a persisted Windows variable only when its stored value, expanded, is this process's; the user's value stands before the machine's.

**Apply is all-or-nothing (since 3.24.16).** Every new value is built first; Apply is refused if any value changed since the analysis (checked again immediately before the first write); only the path sets it changes are backed up, and it stops if a backup fails; each write is verified by reading it back, and everything is undone on a failure.  A new variable that a value which could not be put back still uses is kept, named in the message and recorded for Remove Unused ( 4.4.14 ).  An unticked proposed variable is not used in any rewritten entry.  Only macros that resolve the same in both IDEs and every session are reused, the other IDE's variable names count as taken, an existing Windows user variable is never overwritten, and relative entries are left alone.

The optional "Also define as Windows user environment variables" box writes the new variables to the Windows user environment as well as the IDE's two lists; very common names ( such as `SRC` or `COMMON` ) trigger a confirmation, because every launched process would inherit them.

#### Remove Unused... (New in 3.24.16)

Removes the variables the Compactor created that nothing refers to any more.  It searches every IDE registry setting, the Windows user environment and every open project's options, `.dproj` and option sets, says plainly that closed projects were not searched, and names each file it could not read ( an option set whose path holds a macro is one ).  A variable is deleted only from the places the Compactor wrote it.  The record is in the registry, under `HKCU\Software\DDevExtensions\PathCompactor\37\CreatedVariables` ( `CreatedVariables.pas`; 37 is the BDS version ): one value for each variable, `<places>;<value>`, where the places are a bitmask of `TVariableLocation`.  An IDE started with a profile of its own ( `-r<name>` ) has its record in `...\37\Profiles\<name>\CreatedVariables` ( `CreateForIde`, `IdeProfileName` ), because its variables are under another base key; the record without a profile, older versions' included, is the normal profile's, and older versions do not read the others.  Both IDEs use the same key, read it at each use and write each change at once, so neither can undo what the other did.  The three lists of builds up to 4.18.10 ( `CreatedVariables`, `CreatedEnvironmentVariables`, `CreatedVariableLocations` in the settings file ) are taken over once, by the first IDE that starts; `ListsTakenOver` in the key above then says so, and they are never read again, also when an older build saves them.  A takeover that did not finish is repeated at the next start.  A variable whose value has changed is left alone; one recorded without a value must hold the same text in every recorded place.  One created again with another value keeps only its new places.  Both `$(NAME)` and `%NAME%` count as a use.

A collision can widen a name until it is long ( `$(INFOPOWER4KFLORENCE_LIB)` ); a rule that drops noise segments such as `packages` or `lib` is still an open idea.

---

### IDE Path Sorter (New in 3.8.0, Enhanced in 3.9.0/3.9.1/3.13.4, Renamed in 3.11.3)

User guide: Users Guide.md, IDE Path Sorter.

**Default:** ON.  **Location:** Tools > IDE Path Sorter... ( below Build Tools... ).

#### Features

**Path types:** Library Path, Browsing Path, Debug DCU Path, HPP Output Directory, Namespace Prefixes, Package DCP Output, Package DPL Output, Translated Debug Library Path, Translated Library Path, Translated Resource Path.  **Platforms:** Win32, Win64, and any other the IDE has configured, detected from the registry.

**Platform Category Filter (New in 3.13.4):** the Platform dropdown is filtered by category checkboxes: All, Windows, Android, iOS, ARM, macOS, Linux.  **All** checks every category and shows every platform.  Only categories with installed platforms appear.  Platforms containing "ARM" ( WinArm64C, OSXARM64, iOSSimARM64 ) group under ARM.  Windows comes first after All, the rest alphabetically.  Selections persist across sessions via the registry.

**Duplicate Detection:** duplicates are drawn in red bold: the same folder once macros are expanded, as the Path Compactor counts duplicates ( `PathCompactorCore.PathIdentity`, 4.18.9 ), so `$(BDS)\source` and the folder written out are duplicates ( an entry with a macro the Sorter cannot expand matches only the same text ).  Selecting an entry in the working panel highlights its matches in the original panel.

**Path Count Display (New in 3.9.0)** and **Deleted Entry Counter (New in 3.9.0):** both labels carry the current count; the Deleted counter is compared with the actual difference ( Original - Working ) and shows "Deleted: 2 (Expected: 5) WARNING!" on a mismatch, which means paths were lost unexpectedly ( for example during sorting ).  It resets when paths are loaded or copied from the original.

**Missing Path Detection (New in 3.9.0):** original-panel paths missing from the working panel are drawn pink with maroon bold text; the status bar warns when the counts differ; the original panel's context menu has **Show Missing Paths...**.

**Resizable panels and persistence (New in 3.9.0):** the form's position, size and panel width are saved on close and restored, kept inside the work area of the monitor it was on, or the nearest one left.  The main panel takes the height that is left ( `alClient` ) and `Constraints.MinHeight` keeps every button in view; the backup list ( `BackupsHeight` ) gives way in a low window and gets its height back in a higher one ( 4.0.0 Beta ).  The older `MainHeight` value is no longer read.

**Scroll width:** both lists are owner-drawn, so `SetScrollWidths` sets their `ScrollWidth` from the longest original path, measured in bold because a row can turn bold.

**Restart Reminder (New in 3.9.1):** the message after Apply and after Restore says that Delphi must be restarted, and that until then Save in the Library options of any running IDE would write the old paths back ( `RestartAdvice` ); closing the window after either says it again.

**Validity colouring:** a path is invalid ( blue ) when its macro-expanded folder does not exist or could not be asked for ( `FolderProbe`, shared with the Path Compactor: a server that is off or a drive that is not there is tried once ).  What the disc cannot judge is treated as valid ( `IsCheckableFolder` ): a namespace prefix, an output folder, a relative path, and an entry with an unresolved or divergent macro.  The expansion uses `ExpandLibraryMacros` with the IDE's own Environment Variables keys, not `IDEUtils.ExpandDirMacros`.

**Backup system:** automatic backup before Apply ( checkbox, default on ), manual named backups, a history list, newest first ( `NewestFirst`; timestamp, path type, platform, description ), Restore Selected, Delete Backup.

**Backup Storage:**
```
%APPDATA%\DDevExtensions\LibraryPathBackups<DelphiVersion>.v2.xml
```

Since 3.24.16 the history lives in this `.v2.xml` file, shared with the IDE Path Compactor.  An IDE started with `-r<name>` has library paths of its own and so a file of its own, `LibraryPathBackups<DelphiVersion>.profile-<name>.v2.xml` ( `TLibraryPathBackupManager.CreateForIde` ); backups of older versions, which name no profile, stay with the normal one, and older versions do not read the profiles' files.  The old `LibraryPathBackups<DelphiVersion>.xml` is imported into it once, read only, so an older build running beside this one cannot damage it; old entries keep their timestamp exactly as written.  The history is reloaded under a named mutex on every change and saved atomically, a damaged file is set aside with a warning, a history of either name that cannot be opened now stops the backup with the reason and is tried again next time, and neither a "Before compaction" backup nor one made with Create Backup ( since 4.4.8 ) is ever trimmed.  Apply refuses to overwrite paths changed since the list was loaded, because the working panel was built from the older value.  Restore does not: it replaces whatever is there now, which it reads and backs up first, so nothing is lost.  Namespace prefixes are stored in the history as `Namespace Prefixes`, although the registry value is `Namespace Search Path`: older builds read that name.  A path type this build does not know is kept as stored and cannot be restored.

#### Behaviour notes

- Every path type loads in its stored order ( since 3.26.22; the copy was sorted before, so an Apply made only to delete a path also re-sorted the rest ); sorting is the user's explicit act ( A-Z ), and namespace prefixes are never sorted on load because their order decides unit resolution.
- A sort that would lose paths is cancelled and the working panel restored.
- **Restart required**: until Delphi is closed and reopened, Save in Tools > Options ( Language > Delphi > Library ) would write the IDE's old in-memory paths back over the change ( the closing message says so since 3.26.22 ).
- **Path order matters**: the first matching unit found wins during compilation.

---

### Method Separators (New in 3.23.15)

User guide: Users Guide.md, Method Separators.

**Default:** ON

**Location:** Options > DDevExtensions > Editor > Method Separators

**Credit:** The idea comes from [Tulip Method Separators](https://github.com/SamerAssil/Tulip_Method_Separators) by Samer Assil (MIT licence).  This is an independent implementation built on DDevExtensions' own Pascal lexer; no Tulip source is included.

#### How It Works

The line is drawn across the top edge of the first line of each block.  When comments, compiler directives or attributes sit directly above a routine (no blank line between), the separator moves up above them, so a DocInsight block stays with the routine it documents.  A comment trailing code on the line above is not counted.

Separated by default, in the implementation section only:

- Procedures, functions, constructors, destructors and operators, including `class` methods.  Nested routines and anonymous methods are not separated.
- Class, record, object and interface declarations that have a body.  Forward declarations (`TFoo = class;`), short declarations (`EOops = class( Exception );`) and `class of` types are not.
- `initialization`, `finalization`, and a program's main `begin` block.

Alternative headers for one routine under `{$IFDEF}` / `{$ELSE}` count as one routine.  A block or a class heading opened once in each branch is counted from the first branch alone ( `TrackElseBranches` ).  A second whole body in the `{$ELSE}` belongs to the same routine, also when declarations or nested routines come before its `begin` ( `AlternativeBodyStart` ).  Only `.pas`, `.dpr` and `.dpk` files are marked; include files are not.

The editor buffer is read at most once per paint cycle and at most four times a second by each editor window, and is rescanned only when its text has changed.  Typing, pasting and undo all update the lines within about a third of a second.  A changed buffer over 256 KB ( `ImmediateScanLimit` ) keeps its previous lines and is rescanned outside the paint, 400 ms ( `RescanDelayMs` ) after the last check that saw a change: about 0.4 to 0.7 seconds after typing stops.

Settings ( `TMethodSeparatorsConfig` ): `Active` ( True ), `ShowTypes` ( True ), `ShowSections` ( True ), `ShowInterface` ( False ), `LineStyle` ( dotted, dashed, solid; default dotted ), `UseCustomColor` ( False ), `CustomColor` ( gray ).  Without a custom colour the line is derived from the editor background; a custom colour too close to the background is replaced by the automatic one.  Changes take effect at once, no restart.

#### Can Be Disabled Via

- Options checkbox (persisted in configuration XML)
- Environment variable: `DDevExtensions.DisabledFeatures=MethodSeparators`

#### Requirements

Delphi 13 or later ( V4 ).  Tested on Delphi 13 (`D_D130`).  Drawn through the IDE's code-editor paint notifier (`INTACodeEditorEvents`), in the 32-bit and 64-bit IDE alike; since 4.13.5 the one notifier it shares with Bookmark Guide ( `CodeEditorEventsHub` ), which drops a feature that raises and keeps calling the other.

---

### Parallel Build All (New in 3.25.16)

User guide: Users Guide.md, Parallel Build All.

**IDE versions:** tested on Delphi 13 only; see **Delphi Version Support** below before using it on another version.

**Measured** (Release, Win64, a group of 24 independent applications, 12 logical CPUs): the one-at-a-time build took 145 seconds; 4, 8 and 12 at a time took 52, 38 and 35.  With EurekaLog post-processing: 209 seconds against 73, 53 and 48.  Eight is the default because more gains little.  A group of three small projects gained under a second.

**Location:** the IDE's own Build All Projects ( Project menu ) and the Project Manager's Build All on a group node; settings page Parallel Build All.

#### Delphi Version Support

> **Only Delphi 13 has been tested.**  On every other version this feature has never been compiled or run.  If it misbehaves there, switch it off (Options > DDevExtensions > Build > Parallel Build All > Active, or `DDevExtensions.DisabledFeatures=ParallelBuild`) and Build All is the IDE's own again.

| IDE | Status |
|-----|--------|
| Delphi 13, 64-bit IDE | **Tested** live on 2026-11-10: main menu and Project Manager, a 24-project and a 3-project group |
| Delphi 13, 32-bit IDE | **Tested** live on 2026-11-10 |
| Delphi 12 and earlier | **Not supported** in V4, which is Delphi 13 and later only ( 2026-12-13 ) |

#### How It Works

1. The checks that can hand the build back to the IDE are made, the environment is read ( `rsvars.bat`, with the wait cursor ) and MSBuild is looked for; then all files are saved, as the IDE does before a build.
2. Each project is built with MSBuild in its own process, with the project's active configuration and platform and the environment of the IDE's `bin\rsvars.bat`.  This is a command-line build of each project, so build events run and the build number auto-increments as they do under MSBuild.  The batch file may take 30 seconds ( `RSVARS_LIMIT_MS` ).
3. Order: a project waits for the projects the group says it depends on; a package waits for the packages of the group that it requires; an application or DLL waits for every package in the group that does not itself depend on it.  Everything else builds as soon as a slot is free.
4. Two projects that write their DCUs to the same folder, or produce the same output file ( a second key ), are never built at the same time.  Projects that set no DCU output folder, or one that is their own folder or that of a unit they list, write DCUs beside sources, which can be units they share, so they build one at a time.  A project or dependency the group names by an absolute path ( one on another drive ) is honoured like any other ( since 3.26.22 ).
5. A progress window lists every project with its state and time.  Its title gives the number of projects and the most that build at once ( "24 projects, up to 8 at a time" ), or "all 3 projects being processed" when the group is no larger than that limit.  **Cancel** stops the running builds (their MSBuild processes and all they started are ended, by the job each runs in) and starts no more.  MSBuild saves the counted-up build number into the `.dproj` in place, so one stopped at that moment leaves it cut short: once every process of the job has ended ( `WaitForJobToEnd` ), `PutCutProjectFileBack` compares the file with its bytes from before the build ( `ProjectSaveBrokeOff` ) and puts them back when it is no longer whole, also after an exit code other than 0; what stood in the file is kept as `<project>.dproj.after-build`, because a newer file from another program can look cut too.  A file that cannot be put back sets `ProjectFileDamaged`: it is named, a copy `<project>.dproj.before-build` is written beside it, and the project is not refreshed.  An IDE that is itself killed during such a save cannot repair the file.  After a build that ends by itself `LetJobOutliveClosing` lifts the job's kill-on-close limit, so a program a build event left running goes on, as after the IDE's own build; its output is no longer read, and a write to it fails.  The window stays open when the build ends, so the times and the total can be read; **Close** ( or Enter ) dismisses it.
6. Errors, warnings and hints are written to the Messages view in a **Parallel Build** group; double-click one to open the source line.  `ParseBuildLine` reads a line with a position whatever tool's code it carries ( `E2003`, `MSB3073`, `RC2135` ), and one without a position when it is an error or carries a Delphi or MSBuild code.  When no error, or only MSBuild's own ( `MSBnnnn` ), was read from a failed project, the last 15 other lines of its output are written too ( `UnexplainedFailureLines` ): a build event's own message is ordinary output, followed by `MSB3073` with the exit code.

The Project Manager's right-click Build All on a group node does NOT run the `ProjectBuildAllCommand` action, so it is replaced through `IOTAProjectMenuItemCreatorNotifier` ( item found by `Position = pmmpBuildAll` ); the IDE passes `IsMultiSelect` True for a single selected group node.

**A failed project does not stop the build.**  Unlike the IDE, which stops at the first failure, the projects that do not depend on the failed one are still built; those that do are listed as "not built" with the reason.

**Group order is not a dependency.**  The IDE builds a group top to bottom, so an application that needs a file another application or DLL of the group produces (an embedded DLL, a generated resource) works there by position alone.  Here only the rules in step 3 make a project wait: declare such a dependency in the group (Project Manager > right-click the project > Dependencies...).

#### EurekaLog

MSBuild does not run EurekaLog's post-processing, so Parallel Build All runs `ecc32` itself after a project builds, when all of these hold: the option is on, the configuration is `Release`, the project is an application or DLL (not a package), it has a `<Project>.eof` beside its `.dproj`, and it is not a DUnitX test runner.  A stub `.eof` that only names an `ExternalConfig` is followed to the real profile.  The runner check reads the main source the `.dproj` names ( `DprojMainSource` ).

- Projects left out ( `NoEurekaLogProjects`, matched by project name in `IsLeftOutOfEurekaLog` ): a project that carries EurekaLog in Debug builds only has a `.eof` like any other, and its defines do not tell reliably, so the user names it.  A note says it was left out.
- `ecc32.exe` not found (EurekaLog not installed): the project still succeeds, with a note in the Messages view.
- `ecc32` fails: the project is reported **failed** with "do not deploy", because the file was built without EurekaLog.
- Once `ecc32` has started, the `.eldbg` file it leaves beside the output or the project is deleted, whether it succeeded, failed or was stopped: it switches EurekaLog on in a service.
- The built file is not where it was expected: the project is reported **failed**, because it was not post-processed.  The file is looked for as `<main source name>.exe` or `.dll` ( with the project's LIBSUFFIX, since 4.18.11 ) in the project's `DCC_ExeOutput` folder, with `$(Platform)` and `$(Config)` replaced and, since 3.26.29, any other `$(NAME)` the build's environment defines (`$(BDSCOMMONDIR)`, `$(BDS)`, an environment variable) expanded as MSBuild does; the DCU folder used to keep two builds apart is worked out the same way.  An output folder using a macro the environment does not define, or an MSBuild property defined elsewhere, is still not found.  Switch "Run EurekaLog" off for such a group.
- An exe or DLL found there but older than the start of the build ( less two seconds, for file systems that keep coarse times ) is an earlier build's: the real output went elsewhere ( or to a network share whose clock runs behind ).  It is left alone and the project is reported **failed** ( 4.4.10 Beta ).  A build writes the file again even when nothing changed.
- A run of `ecc32` may take 5 minutes ( `ECC32_LIMIT_MS` ).  It rewrites the built file in place, so after a **Cancel** it gets 15 seconds to finish ( `ECC32_CANCEL_GRACE_MS` ); stopped after either limit, the unfinished file is deleted.  A cancel that arrives after the file was written and before `ecc32` leaves it built but not post-processed: the project is reported as cancelled, with the note "not run - do not deploy".

The EurekaLog rules in `ParallelBuildCore` are a deliberate RTL-only port of those of our own build tool: change both together.  Two differences are meant: a project listed as left out gets no EurekaLog in any build ( that tool post-processes the Debug build of such a project instead ), and `ecc32` not being installed is a note, not a failure.

#### When the IDE's Own Build Runs Instead

Build All Projects falls back to the IDE's one-at-a-time build when: the feature is switched off; fewer than two projects are open; a project is not a Delphi `.dproj` or has never been saved; a program is being debugged (the IDE asks to end it first); a package of the group is loaded in the IDE as a design-time package (its `.bpl` is locked; the package is known by its name and the LIBSUFFIX of its `.dproj` or its source, `IsProjectPackageName`; Delphi 13's 64-bit IDE cannot overwrite it either, with or without DDevExtensions: E2042 ); or the build environment cannot be read or MSBuild is not found (a message says why first).  For a group of two or more, a reason that is one of its projects or a running program is written as one line to the **Parallel Build** message group ( `SayBuiltByIDE` ).  Nothing is saved before these checks.

A parallel build is not seen by Build Statistics or by the style check after compile ( see Build Statistics ).  Build All used again while a parallel build is running does nothing.

#### Options

| Option | Default | Meaning |
|--------|---------|---------|
| Active | On | Off gives the IDE's own Build All back |
| Projects built at the same time | 0 | 0 = automatic: one per logical CPU, up to 8.  1 to 32 sets it |
| Run EurekaLog ( ecc32 ) | On | The post-processing step described above |
| Leave out these projects | empty | Project names, separated by semicolons or commas, that get no EurekaLog step ( `NoEurekaLogProjects` ) |
| ecc32.exe | empty | Empty = EurekaLog's own folder for this IDE; the page shows the path in use and whether it exists |

Settings are stored in the `ParallelBuild` node of the settings file and apply to the next Build All.

- Environment variable: `DDevExtensions.DisabledFeatures=ParallelBuild` (the feature is then not loaded at all)

---

### Release Compiler Unit Cache

User guide: Users Guide.md, Release Compiler Unit Cache.

**Mechanism:** before each compile calls the compiler's own routine that clears the units cached from other projects, and since 4.1.2 those of the compiled project's other platforms ( `SetClearCompilerUnitCacheOtherStates`, `CompilerClearOtherStates.pas` ), in the standard form or, with "Release only if memory usage is high", the High form ( the more aggressive release, when memory is high ).  Needs the compile hook, so it is 32-bit IDE only.  It knows the compilers of Win32 and Win64 ( `cClearCompStatePlatforms` ); what a project compiled for another platform keeps stays.

**Defaults:** OFF ( High: ON in code ).

**Location:** the Compilation page.

---

### Reload Changed Files

User guide: Users Guide.md, Reload Changed Files.

**Default:** always on, 32-bit IDE only.  `Source/Editor/FrmReloadFiles.pas` redirects the IDE's `Docmodul.CheckFileDates` and shows one dialog for every changed module; files changed while it is open are added to its list.  It needs `DocModuleHandler.pas`, whose Win64 version is a stub.  The diff tool is the first found of Beyond Compare ( registry ), the IDE's own `BCompareLite.exe` beside `bds.exe`, TortoiseSVN, TortoiseGit and TortoiseHg ( registry ); without one the Diff controls are hidden.  Modules with unsaved changes start unticked and reloading them asks first, also when the IDE calls with `NoPrompt`.  `ReloadFilesCore.ChooseReload` decides ( 4.1.2 ), as the IDE's own routine does: a module that cannot be reloaded and has no dependent modules, a project group, is skipped, and one without unsaved changes is reloaded unasked when the environment option `AskToReloadModifiedFiles` is off.  Diff copies are written by `ReloadFilesCore.EncodeLikeDisk` and deleted at unload.  `DisabledFeatures` name: `ReloadFiles`.

---

### Remove Explicit* Properties

User guide: Users Guide.md, Remove Explicit* and TextHeight Properties.

**Default:** OFF

**Location:** Options > DDevExtensions > Forms > Form Designer ( `FormDesigner` node; property `RemoveExplicitProperty`, box `chkRemoveExplicitProperties` ).  Source: `Source/FormDesignerHelpers/RemoveExplicitProperty.pas`.

**Caution:** These properties are used by the IDE for anchor calculations.  Only enable if you understand the implications.

**Hook:** installed by `TFormDesigner.UpdateHooks` as `SetRemoveExplicitPropertyActive( Active and RemoveExplicitProperty )`, through `InstallFullReplaceHook` ( a 14-byte absolute jump, so it applies on Win32 and Win64 alike ).  The page's `Active` is the master switch for every Form Designer feature; its box also enables or disables the others.

---

### Remove TextHeight Property (New in 3.2)

User guide: Users Guide.md, Remove Explicit* and TextHeight Properties.

**Credit:** Based on work in the [DelphiPraxis fork](https://github.com/DelphiPraxis/DDevExtensions).

**Default:** OFF

**Location:** Options > DDevExtensions > Forms > Form Designer ( property `RemoveTextHeightProperty`; source `Source/FormDesignerHelpers/RemoveTextHeightProperty.pas`; installed with `InstallFullReplaceHook` ).

#### How It Works

When enabled, the TextHeight property is read from existing DFM files but never written when saving. TextHeight is purely informational and is recalculated at runtime based on the form's font.

> **No option for PixelsPerInch** ( removed in 4.7.24 ): Delphi 13 writes a data module's `PixelsPerInch` only when it is not 96, and then the file needs it, because the module's size and its components' positions are saved in that scale.  The former option left it out and so lost the scale.

---

### Replace Open File At Cursor

User guide: Users Guide.md, Extended IDE Settings.

#### Improvements

- The folders are searched in this order: the folder of the unit in the editor, the project's folder, the IDE's current directory, the search paths of the project and of the group's other projects, then the IDE's library and browsing paths.  A name that two folders hold is opened from the first
- The search path and the unit scope names are read through `ActiveBuildConfiguration`, so a value set for the active platform only is seen
- Relative search-path entries are taken from the project's folder by name; since 3.26.36 the IDE's current directory is neither changed nor searched first

---

### Package Loading Shown in the IDE's Title

User guide: Users Guide.md, Small automatic helpers.

**Mechanism:** `HookedLoadPackageEx` ( `Source/DSUFeatures/DSUFeatures.pas` ) stands in for `LoadPackage` in the import table of `coreide`.  While a package loads and the main window is visible, it adds `[Loading <package>]` to the main window's title and shows the busy cursor, and puts both back afterwards.  When the import cannot be replaced, a line in the Messages view says so.  Always on, both IDEs ( until 4.6.18 it looked for the 32-bit name only, so nothing happened in the 64-bit one ); `DisabledFeatures` name: `DSUFeatures`.

---

### Search Bar at the Top (New in 3.28)

User guide: Users Guide.md, Extended IDE Settings.

#### How It Works

- The IDE has its own undocumented setting for this: the REG_SZ value `TopSearchBar` = `1` under its `Globals` key ( `HKCU\Software\Embarcadero\BDS\37.0\Globals` ).  It reads the value at start-up and aligns `TEditWindow.SearchPanel` to the top every time the bar is shown.  The check box only writes the value or deletes it ( `TDSUFeaturesConfig.SetTopSearchBar`, through `WriteTopSearchBar` ); no IDE code is hooked, so it works in the 32-bit and 64-bit IDEs alike.
- The value is read back from the registry when the options load, so a value set outside DDevExtensions shows as ticked.
- Moving the panel from an expert does not work: the IDE resets its `Align` to the bottom every time the bar opens.  Do not load another expert that moves the panel ( such as XE Plus Pack's Find Bar Position ) beside this setting.
- Undocumented: check it after a RAD Studio update.

---

### Delete Global Atoms of Killed Programs (New in 4.18.11)

User guide: Users Guide.md, Extended IDE Settings.

**Default:** ON.  **Setting:** `DSUFeatures.CleanupDebuggeeAtoms`.  **IDEs:** 32-bit and 64-bit.  **Sources** ( `Source/DSUFeatures` ): `VclAtomSweepCore.pas` ( the rules, RTL only, tested ), `VclAtomSweep.pas` ( the Windows calls and the thread ), `CleanupDebuggeeAtoms.pas` ( the IDE's debugger notifier ).  Ported from upstream's commit `8866a6e` with stricter rules ( README, "Third-party code included" ).

#### How It Works

- The VCL registers `Delphi<pid>`, `ControlOfs<hinstance><threadid>` and `WndProcPtr<hinstance><threadid>` with `GlobalAddAtom` and deletes them only in its finalization; FireMonkey does the same with `FIREMONKEY<pid>_<threadid>` and the same `ControlOfs` name.  A killed program leaves them, and Windows clears the table ( 16,384 places ) only at log-off.
- Ending the thread waits on its handle, not through `TThread.WaitFor`, which runs every call queued for the main thread ( 4.5.17 Beta ).  As the IDE closes, the Welcome page's GetIt feed ( `WelcomePage.Plugin.GetItFeed370` ) can leave such a call behind for a package already unloaded.  Delphi can fault on it by itself: it did in 3 of 3 closes of a new profile with DDevExtensions not loaded ( 2026-12-24 ).
- A lowest-priority thread judges the table 30 seconds after the feature starts, 1.5 seconds after `IOTADebuggerNotifier.ProcessDestroyed`, and every 5 minutes.  The mutex `Local\DDevExtensions.VclAtomSweep` lets one IDE sweep at a time.
- An entry goes only when no living process can own it, on two readings in a row, and only the references read are released.
- A thread entry is kept while any living VCL or FireMonkey process has anything at its address ( `VirtualQueryEx` ), except at the program's own address when its main thread has an entry there.

#### Limits

- **A process that cannot be inspected** ( an elevated one ) counts as the owner of every thread entry, with one exception, taken deliberately ( `TStaleAtomFinder.IsSettledUninspected` ): it has one copy of the VCL and no FireMonkey, and its main thread has exactly one `ControlOfs` entry, with one reference, which is then taken to be that copy's.  The risk accepted with it: that entry is a dead program's under the same thread id, and the one copy is in a DLL whose loading thread has ended; the DLL's live entry would then go.
- Leftovers whose address is in use in a living VCL or FireMonkey process stay until it ends, so a sweep seldom removes everything.
- The 32-bit IDE cannot look into 64-bit programs, so it often removes only the `Delphi<pid>` and `FIREMONKEY<pid>_<threadid>` entries.
- A sweep that fails is reported to the debug output and tried again at the next interval.  A sweep under way ends between two entries when the IDE closes.  `DDevExtensions.DisabledFeatures=DSUFeatures` turns the sweep off too.

---

### Set Versioninfo

User guide: Users Guide.md, Set Versioninfo.

**Default:** always on.  `Source/ProjectSettings/FrmProjectSettingsSetVersioninfo.pas`; the menu item `ProjectSetVersionInfoItem` is added to the Project menu.  A number field that does not hold a whole number in its spin button's range is refused before anything is written, and `SetProjectVersion` returns whether it changed anything ( 4.4.5 Beta ).  A project that raises is caught by itself and named at the end; the others are still changed.  The list has one highlighted project, the one the fields show; Apply to selected gives it tick boxes and changes the ticked projects, or the highlighted one when none is ticked ( `GetApplyProjects` ).  A settings save that fails when the window closes is reported and does not affect the result.  A text with a `;` is refused too, before anything is written: it ends a key in `VerInfo_Keys` ( `IsVersionInfoValue`, 4.4.8 Beta ).  Each Apply writes only its own field, to every build configuration ( every platform, or the active one ) whose value differs, owners first ( `TOwnersFirst`, 4.4.9 Beta ), so one that inherits the value gets no copy.  Increment adds to each configuration's own numbers.  Version info and icon are read through `ActiveBuildConfiguration` ( `Source/Shared/IDE/ProjectResource.pas` ), the active configuration's platform when it has one.  Applying an icon removes `Icon_MainIcon` from every other configuration and platform and sets it on Base.  Icon files are read by `Source/Shared/IconData.pas`.  `DisabledFeatures` name: `ProjectSettingsSetVersioninfo`.

---

### Show All Inheritable Modules

User guide: Users Guide.md, Show All Inheritable Modules.

**Default:** OFF

**Location:** Options > DDevExtensions > IDE > Extended IDE Settings ( "Show all inheritable modules (Projectgroup support)" ).

**What it changes:** in Delphi 13 the "Select frame to insert" window of the Tool Palette's Frames item asks for the list.  View > Forms, Project > Options and New > Inheritable Items do not ( tried live in the 64-bit IDE, 2026-12-24 ).  The IDE itself drops from that list every frame whose `.dproj` entry has no `<FormType>dfm</FormType>`, the project's own included, so a test project written by hand needs it ( 2027-01-02 ).

**Implementation:** `TDSUFeaturesConfig.SetShowAllFrames` ( `Source/DSUFeatures/FrmeOptionPageDSUFeatures.pas` ) replaces `TDelphiProjectModuleHandler.GetFormList` in `delphicoreide` with `InstallFullReplaceHook`, and adds the list of each package in the group ( `TPascalProjectUpdater.GetFormList`, on Win64 looked up when the option is switched on: without it the option says it could not be applied ).  It calls the IDE's own function between `SuspendFullReplaceHook` and `ResumeFullReplaceHook`, which also put back another plug-in's patch that lay on top; property `ShowAllFrames`, default False.  A function that is missing or cannot be replaced writes a line to the Messages view.  Both IDEs; the 64-bit one since 4.5.17 Beta.

---

### Show Project for Active File

User guide: Users Guide.md, Show Project for Active File.

**Mechanism:** decorates the Project Manager's tree with a project-name suffix.  32-bit IDE only: on the 64-bit IDE the tree-import lookups against the 64-bit `Idevirtualtrees` BPL fail ( different C++ name mangling ), so the value is kept in the XML for the 32-bit IDE and the hook is not installed.  It is put in through `SwitchHook`: a tree that lacks one of the functions ( `TIDEVirtualTreeHandler` raises ) costs this option alone and writes a line to the Messages view.

**Default:** ON.  **Location:** the Projects page ( on Extended IDE Settings before 4.6.4; still stored there as `DSUFeatures.ShowFileProjectInPrjMgr`, see Activate Project, The Projects Page ).

---

### Smart Desktop (New in 4.5.4)

User guide: Users Guide.md, Smart Desktop.

**Credit:** The idea is XE Plus Pack's Smart Desktops ( Jeremy North, JED Software ); code written by Ian Branch and Claude Code, first for Plus Pack ( Dave Nottage, Delphi Worlds ), as `PP.AddIn.SmartDesktop`, `PP.DesktopSettings`, `PP.NTAAddInOptions.SmartDesktop`, whose table replaced XE Plus Pack's drag-and-drop lists.  XE Plus Pack's Dropbox synchronisation and its "prompt if the monitors change" option are not carried.

**Default:** ON, with every desktop "(Delphi's own)", so nothing changes until one is chosen.  "(Delphi's own)" writes nothing: the IDE keeps the desktop already set, which may be one Smart Desktop wrote on an earlier start ( for another monitor count ); nothing is restored.  `DisabledFeatures` name: `SmartDesktop`.

#### How It Works

- `Source/SmartDesktop/SmartDesktop.pas` is an **expert loader** ( `RegisterExpertLoader` ): it runs inside `InitWizard`, as the IDE loads its experts.  Delphi 13 reads the `Session` values naming its desktops only after the experts have loaded ( proved by Plus Pack with a throwaway expert, 2026-12-12 ), so the write decides the desktops this session opens with.  A late loader runs once the main form is up, after the desktop has been read: too late.
- It takes the row for `Screen.MonitorCount` ( a 0 from a headless session counts as one ) and writes, under the running IDE's base key ( `IOTAServices.GetBaseRegistryKey`, so a `-r` profile keeps its own ) `\Session`: `StartupDesktopName`, `DefaultDesktopName` and `RuntimeDesktopName` for each desktop chosen whose `.dst` file exists in the IDE's application-data folder, then `DesktopName`, the one Delphi opens with: the Startup desktop, or the Editing one when no Startup desktop applies ( XE Plus Pack's rule ).  A desktop left as "(Delphi's own)", or deleted since, is not written.
- The write is value by value ( `WriteSessionValues` ): the key is opened, created only when missing, never deleted or recreated, and nothing is opened when there is nothing to write.  A refusal raises `ERegistryException`; the feature catches it ( and `EInOutError` / `EOSError` from listing the desktops ), logs it with `OutputDebugString` and shows it once the IDE's message loop runs ( `TThread.ForceQueue` ): a modal box at expert-load time would sit behind the splash screen and the IDE would look hung.  Any other exception is a defect: it is raised again from that queue once the message loop runs, so the IDE reports it as its own, never behind the splash screen.  The rest of DDevExtensions loads.
- It writes once and registers nothing at the IDE but its options page.  It does not touch how the IDE loads or switches a desktop, so it works beside Focus Editor ( `TDesktopStates.LoadDesktop` hook ) and Extended IDE Settings' debug-desktop editor fix ( `LoadRuntimeDesktop` hook ).
- The rules are in `Source/SmartDesktop/SmartDesktopCore.pas`, free of the IDE and tested ( `TestSmartDesktopCoreDUnitX` ).  Stored in the `SmartDesktop` node of DDevExtensions' XML settings: `Active`, and `Desktops` as `Monitors2.Debug=Name` lines ( Plus Pack's key names ).
- The options page builds its table as a `TGridPanel` in code: the row captions take what they need and the three desktop columns share the rest, each row as tall as its drop-downs, so it fits the IDE's font and the page's width.  A choice whose desktop has been deleted stays listed, so saving the page does not lose it.

---

### Sort Projects in Group (New in 3.21.9)

User guide: Users Guide.md, Sort Projects in Group.

**Default:** ON.  **Location:** Tools > Sort Projects in Group... ( placed after IDE Path Sorter when that item exists, else after the first Build item ).

#### How it works

The IDE has no API for reordering a project group's members and only reads the order from the `.groupproj` when the group is opened. The command therefore:

1. Saves the active project group.
2. Sorts the text before closing anything, then writes a time-stamped backup (`<name>.groupproj.<yyyymmdd-hhnnss>.bak`; an earlier backup is never overwritten, and if the backup cannot be written nothing is changed) and replaces the `.groupproj` atomically, keeping its BOM — with the projects sorted across **all three** places each project is listed (the `<ItemGroup>`, the per-project `<Target>` blocks, and the `Build`/`Clean`/`Make` `CallTarget` lists; the Project Manager order follows the `<Target>`/`CallTarget` sections, so sorting the `<ItemGroup>` alone has no effect).  Since 3.24.16 whole blocks are moved verbatim and only the names in the `CallTarget` lists are reordered, so `DependsOnTargets` build dependencies, the IDE's sanitised target names, indentation and line breaks are kept.
3. Closes and reopens the group so the IDE reloads the new order (the group is always reopened, even after a failure), then reselects the previously active project.

A confirmation prompt warns that the group will be reloaded and that the build order changes.  The command no-ops (with a message) when the projects are already sorted or the group has fewer than two members. Disable via `DDevExtensions.DisabledFeatures=ProjectGroupSorter`.

---

### Start Parameters

User guide: Users Guide.md, Start Parameters.

**Default:** on, with its toolbar ( `DDevExtToolbarStartParameters` ) hidden in the default desktop.  Sources: `Source/StartParameterManager`.  `DisabledFeatures` name: `StartParameter`.

The chosen parameters are applied through hooks of `TDebugger.Run( TOTARunMode )` and `TDebugProjectOption.GetRunParams`: while the first is at work, the second answers its first call with them, for Run and for Run Without Debugging alike.  The 64-bit IDE has this since 4.5.17 Beta ( `StartParameterRun64.pas`, `InstallFullReplaceHook` ).  There `GetRunParams` is declared with its result as a second argument: a method takes the object first and the place for the string second, a plain function the other way round.  The project is not changed.  Changing its run parameters in `BeforeProgramLaunch` instead comes too late for that launch and leaves the project modified ( tried ).  Load Process keeps the parameters typed in it.  When either function is missing in the IDE or cannot be patched nothing stays hooked; the list's hint says so, and a line in Messages gives the reason.  The choice is saved as `ActiveParam` in `<project>.params.local`.  It counts once the toolbar has been shown in the session ( the list needs its window ); hiding the toolbar again does not switch it off.  Run in Console applies it too.  An entry without its `Name` or `File` is reported; it, and a `Macro` with attributes or text its kind has no place for, is written back as it was found, and a `.params.local` is deleted only when it holds nothing but the choice ( 4.4.8 Beta ).  Run reads the files again before it asks which entry is chosen ( `GetActiveParams`, 4.4.13 Beta ).  The stored choice ( `StoredName` ) is kept while its `Condition` does not hold; `SelectedName` is then empty.  A macro's file is read by its byte-order mark, else as UTF-8 when valid, else as ANSI.  When only the `.params` file cannot be written, `Select` raises `EStartParameterIncludeError` once: the choice is saved.

`<project>.params` is XML:

```xml
<?xml version="1.0" encoding="utf-8"?>
<StartParameters>
  <Include File="$(ParamFilePath)\..\GlobalParams.params" Force="true"/>
  <Macro Name="DB">MyDB</Macro>
  <Macro Name="TOKEN" FromFile="C:\Somewhere\Token.txt" Line="4"/>
  <Param Name="My parameters">-x -y -d $(DB)</Param>
  <Include File="$(ParamFileName).local" />
</StartParameters>
```

- `Include` ( `File`, optional `Force`: True reports a missing file ), `Macro` ( a value, or `FromFile` with optional `Line` and `RegEx` ) and `Param` can each carry a `Condition`, such as `exists('file')` or `'$(DB)' == ''`.  A relative name in `exists()` is resolved against the folder of the file the `Condition` is in, as `Include File` and `Macro FromFile` are ( `ResolveRelativePath` ).  In a condition `/` gives the exact quotient, `mod` also works on fractions, and strings are compared by the text between their quotes, case-sensitively.
- Predefined macros: `ParamFileName`, `ParamFilePath`, `Year`, `Month`, `Day`, `MonthShortName`, `MonthName`, `LastMonthShortName`, `LastMonthName`, `LastYear`.  The file the toolbar's Create command writes lists them all.

`TProjectStartParams` ( `StartParameterClasses.pas`, no ToolsAPI ) holds one project's files.  `Refresh` reads everything again when a file of the tree appeared, changed or went, or the last load failed; `Select` refreshes, then saves.  A save or delete refuses a file that is not as it was read.  A save puts the choice and a new `Include` into the text of the file ( `TParamsFileText` ), and every other byte stays; the result is used only when the XML reader finds the expected content in it.  The XML is written anew only for a new file, when an entry was changed or removed in code or has an older build's `FormFile` attribute, or for a text it cannot follow ( UTF-16 without a byte-order mark, say ).  A file another program holds is tried again for about a quarter of a second; one that still cannot be read is left as it is, and the save raises.  Conditions are evaluated at each refresh; an `Include` whose `Condition` is false gives no parameters and no macros.  A `Condition` that cannot be evaluated costs only its own entry: it counts as false, and `RequireConditions` names it with the reason.  What is wrong with an entry or an included file is kept with it ( `LoadProblems` ), a missing forced file being looked for in the state its list has, so that a pick which writes or deletes it counts at once, and raised at every refresh until it is corrected, also when nothing is read again; it does not stop a choice being saved.  The toolbar marks the choice with "(!)" while a problem lasts, and a run shows it again when it hides the stored choice ( `ChoiceUnavailable` ).  A problem is told once for the same message and files ( `IsNewProblem` ), and saving a choice does not make it new.  While the IDE's main window is hidden it goes to `UserNotices` ( `Source/StartupNotices.pas` ), which shows it once the IDE is up; a fault of the plug-in itself ( `IsOurFault` ) is shown at once.  An apostrophe in a macro inside a quoted string of a `Condition` is text; a macro outside quotes is part of the expression.

An included file that cannot be read ( broken XML, another root element, one that includes itself ) costs only its own entries ( 2026-12-25 ): the problem is reported with the file's name, the entries after the `Include` are read, and the file is tried again at each refresh.  It is not reported while the `Include`'s `Condition` is false, only once it holds.  Only nesting deeper than 30 ends the load.  Such a file does not stop a choice being saved, unless it is the `.params.local` file.  Comments inside a `Param` or `Macro` are no part of the value and stay in the file; tags inside one are reported.  `ResolvedValue` puts a value of several lines on one: each run of line breaks, with the indentation after it, becomes one space.  `HasUnsavedEdits` lets `Select` refuse a `.params.local` that is open with changes not saved ( and leave such a `.params` alone ); `WrittenFiles` names what it wrote, which `TProjectParameters.Select` reloads in the editor.

`TProjectParameters.ModuleRenamed` copies both files when a project is saved under another name.  Only a project that was active while the toolbar had its window has such an object ( `UpdateStartParameters` makes it ), so for any other project nothing is copied.

The hook answers a read only: `GetRunParams` reads `Debugger_RunParams` from the project's configuration and is not how the `.dproj` is written ( read in `coreide370.bpl`, 2026-12-25 ).

---

### Structure View Collapse (New in 4.4.3)

User guide: Users Guide.md, Structure View Collapse.

**Credit:** The idea is XE Plus Pack's Structure View add-in ( Jeremy North, JED Software ); code written by Ian Branch and Claude Code, first for Plus Pack ( Dave Nottage, Delphi Worlds ), as `PP.AddIn.StructureView`, `PP.StructureViewSettings`, with XE Plus Pack's three behaviours Plus Pack had left out.  The retry timers run on `TIntervalTimer` ( `Source/Shared/IntervalTimer.pas`, written anew in 4.4.16 ).

**Default:** ON, with no shortcut: XE Plus Pack's `Ctrl+Alt+Shift+S` is Refactoring Light's Change Signature, so the user binds one.  Make active after collapse OFF; auto-collapse OFF.

**Location:** `DisabledFeatures` name: `StructureViewCollapse`.  The shortcut box on the Key Bindings page, "Collapse Structure View:", is disabled when the feature is switched off by `DisabledFeatures`.  The options page is Editor > Structure View.

#### How It Works

- `Source/StructureView/StructureViewCollapse.pas` registers an editor key binding for the shortcut while the feature is on and a shortcut is set that can be used ( `BindableCollapseShortCut`: with Ctrl or Alt, or a function key ).  Saving options redoes only what changed: the binding for another key, the editor notifier when auto-collapse was switched.  Saving the Key Bindings page with a changed shortcut binds the new one at once, with no restart and without restarting the IDE's keyboard services.  The IDE also calls the binding for the key with further modifiers held; only the exact shortcut is taken, and any other is left to its own command.
- The collapse calls the IDE's own tree ( `StructureViewForm.VirtualStringTree1` ) through RTTI: `FullCollapse` for the whole tree, and for "make active" the marks are cleared ( `ClearSelection` ), the top node ( `GetFirst` ) is made the focused node and marked through the tree's `Selected[ ]` property, then the tree takes the keyboard focus ( 4.4.17; no key presses are sent ).  A member that is missing ( a changed IDE ) raises `ENotSupportedException`; auto-collapse then stops trying until the options are saved again, so it is reported once.
- Auto-collapse listens to the IDE's editor services ( `INTAEditServicesNotifier.EditorViewActivated` ).  Only for the source editor ( never the form designer ): when the Structure View still shows the designer's structure it clears the context so the IDE builds the source's, collapses at once, and collapses again after 1000 ms and 500 ms more ( XE Plus Pack's Auto Timer 1 and 2 ), each retry only while the source editor is still current.  The retries start even when the tree is still empty.  The shortcut starts no retries.
- The key binding, the notifier and the two timers are taken out when the feature is destroyed at wizard shutdown, through `TIndexedLifetime.ReleaseAndNil`; a refusal from the IDE is raised, never swallowed.
- The rules are in `Source/StructureView/StructureViewCollapseCore.pas`, free of the IDE and tested ( `TestStructureViewCollapseDUnitX` ).  Stored in the `StructureViewCollapse` node of DDevExtensions' XML settings ( `Active`, `MakeActive`, `AutoCollapse`, `CollapseShortCut` ).

---

### Switch Project for File

User guide: Users Guide.md, Switch Project for File.

**Mechanism:** hooks the project group's compile-active call ( 32-bit IDE only ) and, when the current module is neither in the active project nor in one of its direct or indirect dependencies, shows `TFormSwitchToModuleProject`.  Yes switches permanently; with the "Switch temporarily" box ticked ( remembered ) it compiles the chosen project through the original call and restores the active project in a `finally`, and the progress dialog's auto-close option is set around that compile.  When the project group's function, or `TAppBuilder.Compile` ( found through RTTI ), is missing at start-up and the option is on, one line in the Messages view says that the question is not asked.

**Default:** ON.  **Location:** the Projects page ( stored as `CompileProgress.AskCompileFromDiffProject`; on Compiler Progress before 4.6.4, still stored there ).  Since 4.6.4 the dialog names the projects as every project list does and the switch goes through `ProjectActivation.ActivateProjectFile` ( see Activate Project ): it keeps file names across the dialog, and a project gone from the group meanwhile raises an error instead of being made active.  After a temporary switch the original project is made active again as best it can be: if it left the group during the compile, a warning says so once the compile has finished, and the compile's own result and any error stand.

---

### Tab in the Code Insight List

User guide: Users Guide.md, Small automatic helpers.

**Default:** always on, 32-bit IDE only.  `Source/Editor/CodeInsightHandling.pas` redirects `TIDEPopupListBox.EditorKey` so Tab acts as Enter.  `DisabledFeatures` name: `CodeInsightHandling`.

---

### TLabel.Margins.Bottom to Zero

User guide: Users Guide.md, TLabel.Margins.Bottom to Zero.

**Default:** ON

**Location:** Options > DDevExtensions > Forms > Form Designer ( property `LabelMargin`, box `cbxLabelMargin`; source `Source/FormDesignerHelpers/LabelMarginHelper.pas`, hook set by `SetLabelMarginActive( Active and LabelMargin )` ).

**Mechanism:** two VMT slots of `TLabel` are replaced: `AfterConstruction` sets `Margins.Bottom` to 0 at design time, and `ReadState` puts the VCL's value back when the label was created by a reader, before its stored properties are read.  A label owned by a control that is neither a form or frame nor the designer's root ( `csDesignInstance` ) is part of a composite control and is left alone: the form file does not hold it.  `TMargins` itself is untouched, so its stored default stays 3 and the 0 is written to the form.

**Why:** Prevents unexpected spacing issues in form layouts when using alignment features.

---

### TODO/FIXME Aggregator

User guide: Users Guide.md, TODO/FIXME Aggregator.

**Purpose:** Scans your project for TODO, FIXME, and other comment markers.

**Default:** ON

**Location:** Options > DDevExtensions > Code Analysis > TODO/FIXME Aggregator

**Access:** Tools > DDevExtensions > Code Analysis > TODO/FIXME Aggregator...

Source: `Source/TodoAggregator` (`TodoAggregatorCore` is `TTodoScanner` with `ParseTodoComment`, `TodoAggregator` the plugin and settings, `FrmTodoAggregator` the window, `FrmeOptionPageTodoAggregator` the options page).  The window and its export use the shared base of the [Dead Code Detector](#dead-code-detector).

#### Detected Patterns

| Pattern | Typical Use |
|---------|-------------|
| TODO | Task to be completed |
| FIXME | Known bug to fix |
| HACK | Temporary workaround |
| BUG | Documented bug |
| NOTE | Important information |
| XXX | Attention needed |

#### Priority Syntax

A priority in parentheses after the tag: `// TODO(high): ...`, `// FIXME(low): ...`.  The scanner maps `high`, `!` and `1` to High, `low` and `3` to Low, anything else (or no priority) to Normal.  A bracket that is no priority is kept behind the text: a single name as `( owner ann )`, other text as written, and the plural's in `BUG(s)` is dropped ( `BracketAttribute` ) (the window's Priority filter lists High, Normal and Low; `medium` in the old examples is Normal).

The IDE's own To-Do format is read as well ( `TTodoScanner`, `{ TODO 1 -oOwner -cCategory : text }` ): the number after the tag is the priority ( 1 High, 0 and 2 Normal, 3 and up Low, none Normal ), the text is what follows the colon, and owner and category are added to it as `( owner Ann, category Report )`.  The scan covers the project's `.pas` files and its own `.dpr` or `.dpk`, not include files.

#### Features

- Filter by category: the list holds the configured patterns, custom ones included (since 3.26.34)
- A tag on a later line of a `{ }` or `(* *)` comment is listed, and opened, at its own line (since 3.26.34)
- Filter by priority
- Sortable columns (`PriorityRank` orders High, Normal, Low)
- Double-click to navigate to source
- Export to CSV, and Copy to Clipboard: the rows shown; columns Unit, Category, Priority, Line, Text, File ( the full path )

#### Configuration Options

- **Enabled**: Master switch
- **Patterns**: Comma-separated list of patterns to detect; an empty list means the default ( `DefaultTodoPatterns` ), and a word given twice counts once

Default patterns: `TODO,FIXME,HACK,BUG,NOTE,XXX`

**When a tag counts (since 3.24.16):** it is a whole word written in capitals, or it opens the comment after any decoration or date (`// @todo`, `/// todo`, `//- todo`, `// 2026-11 fixme`), or it is followed by `:` or `(`.  Prose such as "a bug in" is not reported, and the earliest tag of a line wins.  In a comment of several lines every line that opens with a tag is an entry of its own ( since 4.18.11 ); there the tag must be in capitals, or be followed by `:` or `(`.  The summary gives the number of files that could not be read and names the first three.

#### Results

| Column | Description |
|--------|-------------|
| Unit | Source file name |
| Category | TODO, FIXME, HACK, etc. |
| Priority | High, Normal or Low |
| Line | Line number in source |
| Text | The comment text, its line breaks and runs of blanks made single blanks |

---

### Unreachable Code Detector

User guide: Users Guide.md, Unreachable Code Detector.

**Purpose:** Finds code that can never execute because it follows a statement that always exits the current scope.

**Default:** ON

**Location:** Options > DDevExtensions > Code Analysis > Unreachable Code

**Access:** Tools > DDevExtensions > Code Analysis > Unreachable Code Detector...

Source: `Source/UnreachableCodeDetector` (`UnreachableCodeCore` analyser, `UnreachableCodeDetector` plugin, `FrmUnreachableCodeDetector` window, `FrmeOptionPageUnreachableCode` options page).  The window and its export use the shared base of the [Dead Code Detector](#dead-code-detector).

#### Features

- Scans all Pascal units in the active project and its project file ( `ProjectSources.GetProjectCodeFiles`, used by Code Style and Code Quality too )
- Displays the project name being analysed
- Smart detection that ignores conditional terminators
- Filter results by reason type (After Exit, After Raise, After Break, After Continue, After Halt, After Abort)
- A routine named `Abort` or `Halt` that a project unit declares is no terminator; inside a method the reason carries `(?)`, because the class may inherit a method of that name ( since 4.18.11 )
- Double-click to navigate to source
- Export to CSV, and Copy to Clipboard on the list's menu: the rows shown, in the order shown; columns Unit, Line, Reason, Code Preview, File Path

#### What It Detects

Code that appears after these **unconditional** control flow statements:

| Statement | Description |
|-----------|-------------|
| Exit | Returns from the current procedure/function |
| Raise | Throws an exception |
| Break | Exits the current loop |
| Continue | Skips to next loop iteration |
| Halt | Terminates the program |
| Abort | Raises a silent exception |

```pascal
procedure Example1;
begin
  Exit;
  ShowMessage('Never shown');  // Unreachable - after Exit
end;

procedure Example2;
begin
  raise Exception.Create('Error');
  CleanupResources;  // Unreachable - after Raise
end;

procedure Example3;
var
  I: Integer;
begin
  for I := 1 to 10 do
  begin
    Break;
    DoSomething;  // Unreachable - after Break
  end;
end;
```

A terminator that follows `then`, `else`, `do` or a case label's `:` is conditional and is NOT reported: after `if I = 5 then Break;` the next statement still runs whenever `I <> 5`, however it is indented.

#### Smart Conditional Detection

Conditional terminators are not flagged:

```pascal
if X > 10 then Exit;           // Exit only if X > 10
ShowMessage('Still runs');     // reachable - NOT flagged

if Error then raise Exception.Create('Oops');
DoCleanup;                     // reachable - NOT flagged

for I := 1 to 10 do
begin
  if Found then Break;         // Break only if Found
  ProcessItem(I);              // reachable - NOT flagged
end;
```

Only code after **unconditional** terminators is flagged (`Exit;` then `ShowMessage('Never runs');`, `raise ...;` then `DoCleanup;`).

#### Results

| Column | Description |
|--------|-------------|
| Unit | Source file name |
| Line | Line number of the unreachable code |
| Reason | Why the code is unreachable (After Exit, After Raise, etc.) |
| Code Preview | The unreachable statement |

#### Configuration Options

The plugin keeps **Enabled** and one switch per reason (Check After Exit, Raise, Break, Continue, Halt, Abort), but the options page (`FrmeOptionPageUnreachableCode`) shows only **Enable Unreachable Code Detector** and an information box listing the statements it looks for; the per-reason switches have no on-screen control.

#### Common Causes

1. **Forgotten code** - old code left behind after refactoring
2. **Missing begin/end** - incorrect block structure makes code appear to follow a control statement
3. **Debug code** - temporary Exit/Break added during debugging and not removed
4. **Copy/paste errors** - code duplicated incorrectly

#### Smart Detection Features

1. **Conditional terminators**: code after `if X then Exit;` is correctly recognised as reachable
2. **Case statement branches**: terminators inside case branches (e.g., `0: Exit;`) don't flag subsequent case labels as unreachable
3. **Variables named after keywords**: assignments like `Continue := False;` are recognised as variable assignments, not control flow
4. **Parameter declarations**: `var Continue: Boolean` in procedure parameters is recognised as a parameter name
5. **String literals**: keywords inside strings (including Delphi 12+ triple-quoted multi-line strings) are properly skipped
6. **Comments**: keywords inside comments are ignored
7. **Interface section**: only the implementation section is scanned (no executable code in interface)
8. **Conditional compilation**: reads project defines, follows the unit's own `{$DEFINE}` and `{$UNDEF}`, and evaluates `{$IFDEF}`, `{$IFNDEF}`, and `{$IF}` conditions made of `Defined(X)`, `CompilerVersion` and `RTLVersion` terms joined by `and` / `or`

#### Conditional Compilation Handling

The detector reads the project's conditional defines:

| Directive | Behavior |
|-----------|----------|
| `{$IFDEF X}` | If X is defined in project, scan the block; otherwise skip to `{$ELSE}` or `{$ENDIF}` |
| `{$IFNDEF X}` | If X is NOT defined, scan the block; otherwise skip |
| `{$IF Defined(X)}` | Scans if true, skips if false |
| `{$IF NOT Defined(X)}` | Evaluates negated conditions correctly |
| `{$IF Defined(X) and not Defined(Y)}` | `and` / `or` of `Defined` terms are judged too ( since 4.17.8: before, such a block was skipped ), and grouping parentheses ( since 4.18.11 ) |
| `{$IF CompilerVersion >= 36}`, `{$IF RTLVersion >= 36}` | Answered for the IDE's own compiler ( `GetCompilerConstant` ), so the branch it takes is scanned.  The Dependency Viewer still leaves them open: it lists the units of every compiler |
| `{$IF X}`, `{$IF FooVersion > 3}`, `{$IF Declared(T)}`, `{$IFOPT R+}` | Cannot be settled ( a bare name is a constant to the compiler, not a define ), so every branch of the block is skipped, its `{$ELSE}` too, unless the rest decides, as in `{$IF Defined(X) or Y}` with X defined, never reported; before 4.17.8 a bare `{$IF X}` was taken for `Defined(X)`.  A comparison with a name that may not be declared leaves the whole condition open, because the compiler then takes it as True |
| `{$ELSEIF}` | Evaluated like `{$IF}`, and taken only when no earlier branch was; after one that cannot be settled no later branch is scanned |
| `{$DEFINE X}`, `{$UNDEF X}` | Count from there to the end of the unit, when they stand in a branch that is scanned.  In a block that cannot be settled ( `{$IFOPT D+}{$DEFINE X}{$ENDIF}` ) they leave X open, unless X was as they make it already: every condition that asks for X, `{$IFDEF X}` included, then counts as one that cannot be settled, until a `{$DEFINE}` or `{$UNDEF}` that is scanned settles it ( `ApplyDefine`, `SkipUnjudgedBlock` ).  What an include file defines is not seen |
| `{$ELSE}` | Switches between scanning and skipping appropriately |
| `{$ENDIF}` | Ends the conditional block |

**Example:** if the project defines `ShopUsers`, code inside `{$IFDEF ShopUsers}` is scanned, while code inside `{$IFNDEF ShopUsers}` is skipped.

Since 3.24.16 the defines are the active configuration's, and the compiler's predefined symbols for the target platform (such as `MSWINDOWS`) are included, so `{$IFNDEF MSWINDOWS}` blocks are skipped.  Code that follows a terminator across a conditional directive (`{$IFDEF}`, `{$ELSE}`, `{$ENDIF}`) is treated as belonging to another configuration and is not reported, and a unit that cannot be read is skipped, and named in the summary, rather than ending the scan.

#### Known Limitations

| Limitation | Description |
|------------|-------------|
| **Complex `{$IF}` expressions** | Every branch of an expression that cannot be settled (`Declared`, bare names, other constants) is skipped to avoid false positives. |
| **Assembly blocks** | Inline assembly with JMP or other branch instructions is not analysed. |
| **Complex conditionals** | Only simple `if X then Terminator;` patterns are detected. Multi-statement conditionals may not be recognised. |

#### False Positives

1. **Complex `{$IF}` expressions**: code in blocks the defines cannot settle is skipped rather than potentially flagged incorrectly
2. **Intentional unreachable code**: sometimes left for defensive programming or future use
3. **Complex control flow**: nested conditions or unusual patterns may confuse the detector

This is a static analysis tool and is not perfect; results must be verified manually.

---

### Unused Unit Detector

User guide: Users Guide.md, Unused Unit Detector.

**Default:** ON.  Options page `Unused Unit Detector` in the Code Analysis group; menu item in the Code Analysis group.  Sources: `Source/UnusedUnitDetector` (`UnusedUnitDetector.pas` plug-in host, `UnusedUnitCore.pas`, `FrmUnusedUnitDetector`, `FrmeOptionPageUnusedUnitDetector`).  The window and its export use the shared base of the [Dead Code Detector](#dead-code-detector).

#### How It Decides (since 3.24.16)

Before 3.24.16 the detector never reported anything (it always found each unit's own name in the uses clause).  It was rewritten to err on "used", because a false "unused" leads you to delete an entry the program needs.  A uses entry is reported only when ALL of these hold:

- the used unit's source can be found;
- it has no `initialization` / `finalization` section (or `begin..end.` block), class constructor or destructor, `Register` procedure, `exports` clause, class or record helper, operator overload, file included after `interface` ( since 4.0.2 in the implementation too: it can hold the `initialization` section ) or linked `{$R}` / `{$L}` file other than its own form (`{$R *.dfm}`);
- the entry is not inside a `{$IF*}` block;
- its interface can be read to a sound end: a bracket opened in more than one branch of a conditional, or a list of values closed in more than one or in a block without an else, a type or declaration without an end, or a missing `implementation` keeps it ( `BranchesSplitABracket`, `NextCode` );
- it does not list a unit that must be kept, or one that brings in such a unit in turn, without naming anything of it but a member's name ( `BringsInStartUpCode`, `OwnNames` ).  A unit whose source is not found says nothing, except Delphi's image formats and database drivers ( `IsStartUpLibraryUnit` ): those are known by name only, so a unit that lists one is kept even when it uses that one's names, unless the analysed unit lists it too;
- not one name the unit's interface declares appears in the using unit's code (outside its uses clauses, comments and strings), in an `{$IF}` or `{$ELSEIF}` condition ( `Declared( X )`; `ConditionNames` in `UsesClauseManagerCore.pas`, shared with the Uses Clause Manager ) or in its form.  Since 4.4.8 these names include the values of an enumeration with no name of its own, such as `set of ( opA, opB )`;
- neither names the used unit's own form or data module ( `FormRootName`, shared with the Decirculariser ): a link such as `DataSource = dmMain.dsOrders` needs the entry though the unit need not declare `dmMain` or `dsOrders`.  A used unit whose form cannot be read is not reported ( `TUnitAnalyzer.OnResolveForm` ).

The used unit's source is looked for in the project's own units, its folder and its search path.  Since 3.26.28 search-path entries have their `$(...)` macros expanded and a relative entry (`..\Shared`) is taken relative to the project's folder, as the compiler does (an entry whose macro is not defined is skipped); before, macro entries were skipped and relative ones were resolved against the IDE's current folder, so a unit could be missed or, worse, a different unit of the same name read in its place.

**Inline expansion limit:** a unit can be needed only so that an inline routine from another unit can expand there; nothing names it, so it cannot be detected and may be listed.  Removing it then gives hint H2443 (inline function not expanded): rebuild after removing a unit, and put it back if that hint appears.  The results and the options page show this note (the summary label's hint).

#### Configuration options

- **Enabled**: master switch (disabled: the menu item shows "The Unused Unit Detector is disabled. Enable it in the DDevExtensions options.").
- **Ignore List**: units to skip.  Stored as the list's comma text; the default list is `Windows`, `Messages`, `System`, `SysInit` (case-insensitive, sorted).  "Add to Ignore List" in the results window adds the selected units ( `NamesNotListed` in `UnusedUnitCore.pas`, shared with the Dead Code Detector ).  When the settings cannot be saved the message says why, and that the change lasts only until the IDE closes ( `SaveReportingFailure` ).

The result columns are Source Unit, Unused Unit, Section and Line; the results export to CSV.  The sharing of this rule with the Decirculariser's dead-entry test is noted under the Decirculariser (since 3.26.31).

---

### Uses Clause Manager (New in 3.4)

User guide: Users Guide.md, Uses Clause Manager.

**Default:** ON.  Options page `Uses Clause Manager` in the Code Analysis group; menu item in the Units group.  Sources: `Source/UsesClauseManager` (`UsesClauseManager.pas` plug-in host, `UsesClauseManagerCore.pas`, `FrmUsesClauseManager`, `FrmeOptionPageUsesClause`).

#### How It Works

Three steps.

**Step 1: Build Exports Database**
- Scans the units the project itself lists ( `GetProjectSourceFiles` ), then the project folder and all units in its search paths: a unit listed with a path ( `in '..\Shared\X.pas'` ) is known, and is read rather than a copy of it on the search path
- Parses each unit's interface section to extract exported identifiers
- Builds a database mapping identifiers to their source units
- An open unit is read from its editor, so unsaved interface edits count
- Each used unit's file is compared with what was scanned when a unit is analysed, and read again when it changed ( `RefreshUnit` ), and so is each unit the search for a circular reference goes through, once in an analysis; a move up is refused when one of them cannot be read ( `IsUnread` ) or may use a unit that was not seen ( `HasUnseenUses`: an include file inside the uses clause, or too many conditions ).  Limits: a whole interface uses clause in an include file is not noticed; and when every branch of a conditional ends the uses clause itself, an include file after it counts as inside, so a move up is refused that could be made.  Files that could not be read are in `SkippedFiles`
- The database belongs to the project it was built for: Analyse and Apply refuse, and say so, when another project is active (build it again), and a build that fails leaves no half-built database behind
- Since 3.24.16: relative and `$(...)` search-path entries are resolved (macros expanded, relative entries against the project folder), the project folder itself is scanned, and when two directories hold a unit of the same name the first one found wins, also when that file, or a unit the project lists, cannot be read or is not there: the unit then stays unknown and is not moved, and no copy further on is read in its place ( `FUnreadUnits` )
- The Build Database button reads **Cancel** meanwhile, and a cancelled build leaves no database (since 3.26.34).  Closing the window cancels the build too; the window is released once the build has stopped

**Step 2: Analyze Current Unit**
- Parses the current unit with the Delphi lexer
- Tracks all identifiers used in the interface section
- Tracks all identifiers used in the implementation section
- Matches identifiers to their source units using the exports database
- The list draws a unit whose recommended clause differs from its present one in bold, and the line above it counts them ( `PlacementSummary` )

**Step 3: Generate Recommendations**
- A unit moves only when it is in the database and reads no include file in its interface.  It moves **down** when only the implementation uses it, the interface section includes no file, no unit it passes is unknown, exports a name the implementation uses, or declares a helper as it does, and the two units do not both have inline routines ( `DeclaresInline`: H2445, H2443 ).  Qualified uses ( `Unit.Name` ) and unqualified ones are judged apart.
- An attribute counts as its class: `[TestFixture]` is a use of the unit exporting `TestFixtureAttribute`
- A unit of the implementation clause is moved **up** only on stronger evidence, because moving it can make a circular unit reference or rebind a name: the interface must *refer* to one of its identifiers (a name the interface itself declares, such as its own `procedure Log`, does not count), neither System ( `IsSystemName` ) nor a unit of the interface clause may have that identifier too, and a name after a dot ( `TBase.TItem` ) counts only when a unit of the implementation clause stands before it; nor may an interface unit be unknown, nor may the unit's interface reach this unit
- An escaped name is the name without its `&` ( `BareName` ), for exports, uses entries and references alike
- `Unit.Name` counts as a use of the unit only when `Unit` is a unit of the uses clauses (`Self.Count` and `TAlign.alClient` are not)

#### Applying changes

"Apply Changes" applies all recommendations; the context menu "Move to Recommended Section" moves only the selected units, after asking (since 3.26.34).  Both are one undoable edit.

**How changes are written (since 3.24.16):** moves are planned entry by entry against the editor's current text, re-analysed before applying and checked again after the confirmation.  Only the uses-clause text is rewritten, in one undoable edit with the buffer's own line breaks, so `{$IFDEF}` blocks, comments and `in '...'` paths survive, and the `//` comment behind an entry on its line moves with it; the move is refused when the target clause already lists that unit, when code follows on the line where the comment would end, or when a `//` comment goes on in the line below and would be split ( `CommentGoesOn` ).  A unit with start-up code of its own is not recommended for a move; that includes an old-style `begin ... end.` block, and any doubt counts as one, such as an include file where the block could begin ( `HasInitializationBlock` ).  A missing clause is created (but not after an include directive that may hold one).  A clause shape that cannot be edited safely, or a move that would leave the comment behind a unit beside another one, is refused with the reason, and a write that fails part-way says so and points to Undo.  A unit moved down is inserted first in the implementation clause, a unit moved up last in the interface clause.

#### Decision logic

| Scenario | Recommendation |
|----------|---------------|
| Any identifier in interface | Keep in interface uses |
| Only in the implementation, and no name changes its meaning | Move to implementation uses |
| Not in the database, or a move could change a name | Left where it is, with the reason |
| No identifiers found | Left where it is, reason "review manually" (it may be unused, or used in a way a name search cannot see) |

Reasons produced: "OK - used in both sections", "OK - used in interface section", "OK - only used in implementation", "Only used in implementation section", "Identifiers used in interface section", "No direct usage detected - review manually", "Not in the exports database, so what uses it is unknown - review manually", "Only used in implementation section, but not moved: ... - review manually", "Not moved up ( the interface may use it ): ... - review manually".

#### Handling Ambiguous Identifiers

Delphi takes a name from the last unit in scope.  The tool never picks one of several providers: a move that would change which of them wins is not recommended, and the reason names the other unit.

#### Configuration options

- **Enabled**: master switch.

The results export to CSV; "Copy to Clipboard" copies the selected rows tab-separated.

#### Known limitations

| Limitation | Description |
|------------|-------------|
| **Ambiguous identifiers** | A unit that shares a name with another one is left where it is when the move could change which of them wins |
| **Units outside the search path** | The RTL, the VCL and other units the IDE finds through its library path are not in the database, so they are never moved, nor is a unit moved past one |
| **Initialisation order** | A move can change the order in which units initialise; this is not checked |
| **Implicit uses** | System unit is implicitly used and not analyzed |
| **Generic types** | `TList<T>` and similar generic instantiations require full type analysis |
| **First scan is slow** | Building the exports database requires parsing many files (subsequent analyses are fast) |
| **Cross-project** | Only analyzes the current project's search path |

---

### Watch Property Groups (New in 4.10.4)

User guide: Users Guide.md, Watch Property Groups.

**Credit:** The idea is XE Plus Pack's Watch Property Groups ( Jeremy North, JED Software ); code written by Ian Branch and Claude Code, first for Plus Pack ( Dave Nottage, Delphi Worlds ), as `PP.AddIn.WatchPropertyGroups`, `PP.WatchPropertyGroups`, `PP.WatchPropertyGroupsViews`, Plus Pack 1.8.8; its dockable-window base is `IdeDockableWindow` ( written anew in 4.4.16 ).

**Shortcut:** none until one is set: XE Plus Pack's `Ctrl+Shift+W` is CnPack's Create a Snapshot, so V4 sets none ( plan section 3, Shortcut clashes ).  It is the action's shortcut and is also bound in the code editor, at once on save.  `DisabledFeatures` name: `WatchPropertyGroups`.

**Menu:** View > Debug Windows > Watch Property Groups, after Watches ( the IDE's `ViewWatchesItem`, declared in `coreide370.bpl`; when it cannot be found the item is left out, with a note in the Messages view ).

#### Evaluating

- Each property is evaluated as `object.property` through the debugger ( `IOTAThread.Evaluate`, getters allowed ), one at a time, into the window's own list; no IDE watch is added.  Nothing is evaluated unless a process is paused; the status says why.
- The group is evaluated again at each pause after the process ran, not for the running and pausing the debugger does for an evaluation of its own.  Before each row and at each pause the run asks `IWatchEvaluator.CanBeSeen` ( `IsWindowVisible`; the VCL's `Showing` does not change when a parent is hidden ).  A missed pause is looked at again every 200 ms, and after ten looks ( `cWatchQuickLooks` ) every second until the window is seen or the process runs on.  A busy debugger is retried `cWatchBusyTries` ( 10 ) times from the same row.
- Since 4.4.13 it is evaluated again as well when the user changes memory ( `IOTADebuggerNotifier90.ProcessMemoryChanged`, queued as `wdsMemoryChanged`; ignored while a completion is awaited or after a halt, and dropped by the epoch when an evaluation of its own caused it ) and when another process is current than the one evaluated last ( `IWatchEvaluator.ProcessSwitched`, by process id, asked at each pause report, after each row and at a completion ).  The rows, the wait and the halt of the first process are then given up.  Another thread or stack frame made current is not followed: no notifier reports it.
- An evaluation the debugger defers is awaited without blocking ( a thread notifier, removed on every path ); the rows after it wait.  Only the awaited expression's completion is taken: the IDE's Watches pane, tooltips and Evaluate/Modify complete on the same thread and are ignored.  When the thread has gone before the wait starts, the row shows `(process ended)`.
- A value longer than the debugger's 64K-character buffer ends in `…(cut)`.
- An object that is not a plain dotted identifier ( `a as TFoo`, `@x`, `a + b`, `List[0]` ) is put in parentheses, so the property applies to the whole of it: `(a as TFoo).Caption`.
- A getter that stops at a breakpoint halts the run there and stops automatic evaluation until **Refresh**, a group is shown, or the process ends ( else each pause would call the getter again ).
- The process ending clears the values and says so, also when it ends during an evaluation ( Program Reset during a slow getter ).
- The Modify Property Group dialog takes a name ( not blank, not another group's, in any case ) and the property names, one per line ( blank lines and repeats dropped; a name starting with a dot, such as `.Items.Count`, is appended to the object as it is ).  It remembers its size.

#### For a Developer

- `WatchPropertyGroupsCore` holds every rule and is free of `ToolsAPI` ( tested in `TestWatchPropertyGroupsCoreDUnitX` through a fake debugger ): the property lines, `BuildWatchExpression`, `GroupNameProblem`, the stored text ( `TWatchGroupStore` ) and the run ( `TWatchGroupRun` ).  `WatchPropertyGroupsViews` builds the frame and dialog in code, sized from the IDE's font.
- **Debugger lifetime** ( Plus Pack 1.8.8 ): no `IOTAProcess` or `IOTAThread` is kept past the call that reads it.  Threads are kept as `TWatchThreadKey` ( process and thread ids ) and looked up again, one local per step ( no chained calls ).  `Evaluate` pumps messages, so the thread is looked up again after it; when the session ended inside it, the locals are dropped with `Pointer( L ) := nil`.  The completion notifier is removed through a `TIndexedLifetime` whose remover looks the thread up again and skips a thread whose process has ended.  States are posted to a window, so nothing is evaluated inside the debugger's notification; groups the other IDE changed, found during a save of the settings, are followed by a posted message too ( `PostFollow` ), so nothing is evaluated inside a save, and nothing is raised into a debugger callback: a completion or state that cannot be posted goes through the main thread's queue ( `TThread.ForceQueue` ).  When the IDE shuts the feature down inside an evaluation, the run is cancelled ( nothing more is evaluated, awaited or reported ) and freed as the evaluation unwinds ( `TWatchGroupRun.ReleaseWhenIdle` ).
- Two loaders: the expert loader ( in `InitWizard` ) reads the settings and registers the dockable form, so a desktop can restore the window; the late loader adds the debugger notifier, the menu items with their action and the editor key binding.  At wizard shutdown each takes out what it added: the binding, the menu items, the action and the debugger notifier ( each `ReleaseAndNil`, never a swallowed failure ), then any wait is cancelled and the form unregistered.  Nothing is shown while the IDE loads ( a missing Watches item is a Messages-view note ).
- Settings: DDevExtensions' settings file in `%APPDATA%\DDevExtensions`, node `WatchPropertyGroups` ( `Groups` as JSON, `EditWidth`, `EditHeight`, `ShortCut` ).  Before a change or a save the stored groups are read again and the change applied by name ( `MergedGroupStore` ), so two IDEs keep each other's groups; changes a failed save left unsaved are kept.  An edit starts from the group as it is stored then, and asks before it replaces what another IDE stored in that group meanwhile ( `EditUndoesStored` ); when the groups cannot be read at OK, the name is taken or the answer is No, the dialog opens again with what was typed.  Stored groups that cannot be read are kept as they are and every change is refused; the window's status gives the reason and how to repair it, naming the settings file ( `PluginConfig.ConfigurationFileName` ) and the node.

---

### Window Size Guides (New in 3.27)

User guide: Users Guide.md, Window Size Guides.

**Credit:** The idea is XE Plus Pack's Resolution Selector ( Jeremy North, JED Software ), re-implemented; no source from it is included.  Since 4.2.3 it has an editable list, colours, a line style and a window-size caption, as Plus Pack's Resolution Selector had ( `PP.ResolutionSettings`, `PP.ResolutionDialogs`, `PP.AddIn.ResolutionSelector` ).  Since 4.4.17 the default list and the default colours are our own.

**Default:** ON, showing VGA, SVGA, XGA and WXGA from a list of 17 sizes ( 640 x 480 up to 3840 x 2160, in order of width ), grey and dotted, with the window's own size shown.

#### How It Works

- `Source/FormDesignerHelpers/DesignerSizeGuides.pas` registers an `IDesignNotification`.  When a designer opens, or its selection or contents change, it places ONE unnamed, disabled `TGraphicControl` on the IDE's design surface, behind the designed window, starting at that window's outer top-left corner.  The control paints each enabled guide's right and bottom edges in its colour and the chosen line style, a `W x H` caption below its corner, and the window's own size 8 pixels under its bottom-left corner.  It is repainted only when the window's size or the options change ( selection changes only move it ).
- The control belongs to the IDE's design surface, never to the designed form, so it cannot be streamed into a DFM.  It answers every hit test with "not here" ( `CM_HITTEST` ) and is disabled, so it is never the control under the mouse: clicks, rubber-band selection, drops and hints all reach the surface.
- As in the original, a guide shows where it reaches beyond the designed window; inside the window it is covered by the window itself.  The surface scrolls to show the largest chosen guide.
- A frame is measured by the IDE's window around it ( class `TWinControlForm` ); a data module gets no guides.
- The control is freed when its designer closes, when the option is switched off, and when DDevExtensions unloads ( its class lives in the DLL ).  Each control keeps its window's handle and is dropped as soon as that window has gone, since the IDE can report designer activity after a designer has closed.  Switching the guides on while a form is open shows them at the designer's next activity ( a click on the form ).
- Settings and rules: `Source/FormDesignerHelpers/SizeGuideSettings.pas`, free of the IDE and tested ( `TestSizeGuideSettingsDUnitX` ).  Stored in the `FormDesigner` node of DDevExtensions' XML settings, one published `TFormDesigner` property each: `SizeGuides` ( on or off ), `SizeGuideList` ( `1|Name,WxH,Ratio,1|...`: the format, then every guide in order with its enabled flag; a `%` or `|` in a name is written `%25` / `%7C`, and a name may hold commas ), `SizeGuideUseSameColor`, `SizeGuideColor`, `SizeGuideColors` ( `;`-separated colour names or `$` values ), `SizeGuidePenStyle` ( `psSolid` to `psDashDotDot` ) and `SizeGuideShowWindowSize`.  `SizeGuideNames` ( the enabled guides' names, `;`-separated ) is still written, so 4.1.x reading the same file shows the guides it knows.
- **Migration from 4.1.x:** a file with no `SizeGuideList` takes the default list with exactly the guides `SizeGuideNames` names enabled.  Each of 4.1.x's 15 names ( QVGA, VGA, WGA, SVGA, XGA, XGA+, WXGA, HD, SXGA+, WXGA+, UXGA, WSXGA+, FHD, WUXGA, QHD ) gives a guide of the size it had then: QVGA, WGA, XGA+ and SXGA+, which are no longer in the default list since 4.4.17, are added to it.  A stored guide or colour that cannot be read is left out; a line style out of range takes the default.  The dialogs are `SizeGuideDialogs.pas`.

---

*DDevExtensions - Enhancing RAD Studio since Delphi 2007*

*Original author: Andreas Hausladen*
*Third-party code and credited ideas: see "Third-party code included" and "Ideas credited" in README.md*
*Website: https://www.idefixpack.de/ddev*
