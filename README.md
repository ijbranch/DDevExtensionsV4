# DDevExtensions

With full acknowledgement of Andreas Hausladen .  His Homepage: https://www.idefixpack.de/ddev

In addition, to anybody else who has contributed over the years.  By the git histories, up to the code taken over here, of Andreas's repository ( https://github.com/ahausladen/DDevExtensions ) and the DelphiPraxis fork this one builds on: TetzkatLipHoka, Bart Coppens, Sven Harazim, Fred Schetterer, Stefan Glienke, cmgeuze, baka0815, kalwados, Hiroyuki Hori, Zane Duffield, Oliver Rick, Michael Koch and Joshua Gardner.

A unit's header names `(C) 2021-2025 DelphiPraxis` only where a contributor to the DelphiPraxis fork changed that unit.  Units written for this fork carry no DelphiPraxis line.

The Remove TextHeight feature (v3.2) is based on work from the DelphiPraxis fork: https://github.com/DelphiPraxis/DDevExtensions.  So was Remove PixelsPerInch ( Fred Schetterer, 2021 ), removed in 4.7.24.

Version 4 also has features after **XE Plus Pack** and **Plus Pack**, the later project that set out to bring XE Plus Pack to Delphi 13.  Ideas from XE Plus Pack ( Jeremy North, JED Software ) and Plus Pack ( Dave Nottage, Delphi Worlds ); code written by Ian Branch and Claude Code.  Dave Nottage gave his permission and asked to be named ( 2026-12-25 ).  Both are acknowledged in full, in the About dialog as well; "Ideas credited" below names each feature.

Code from other projects that is included, and the projects whose ideas features re-implement, are credited under "Third-party code included" and "Ideas credited" below.

This is a Best Efforts by Ian Branch & Claude code.  No guarantees.  Whilst care has been taken in creating these enhancements, they are probably not perfect.  Use at your own risk/discretion.

DDevExtensions adds new features to RAD Studio.

**To use it, read [Users Guide.md](Users%20Guide.md)**: every feature, where to find it, its options, and what to do when something looks wrong.  The same guide as a Windows help file, with contents, index and search, is `Help/User Guide.chm`.  [Help.md](Help.md) is for developers.

This version has been extensively re-worked.  Version 4 supports Delphi 13 and later only, in its 32-bit and 64-bit IDEs.  Any identified issues have been resolved.  New features have been added.

## Version numbers

A version has four numbers, such as 4.1.4.21: **major . feature . fix . build**.

| Number | Goes up when |
|---|---|
| Major | DDevExtensions gets a major rewrite or update |
| Feature | A feature is added, changed or removed |
| Fix | Something is repaired |
| Build | The files are built again; it counts on by itself, from one version to the next |

- **The fix number does not go back to 0 when the feature number goes up:** a new feature after 4.0.3 makes 4.1.3.
- **Releases can skip numbers.**  Each change moves the number as it is made, and one release can hold several: 4.1.2 followed 4.0.0.
- **The build number counts on from 1 in version 4.0.0.**  Up to 4.1.3 each version wrongly began at 1 again; 4.1.4 goes on at 21.  In a release every file has the same number, for the 32-bit and the 64-bit IDE ( since 4.1.6 ).
- The higher of two releases is the newer.  Releases are named by the first three numbers; the IDE's splash screen and About box show all four.
- A version marked **Beta** is for trying out and is not a formal release.

The numbers from 4.0.0.0 to 4.28.16 in the version history below, in `CHANGELOG.md` and in marks such as "since 4.18.11" in [Help.md](Help.md) are those of the development builds and betas that led to the release 4.0.0, which holds them all: a higher number there is an older build.

## Supported Delphi Versions

> **Note (2026-12-13):** V4 is Delphi 13 and later, Win32 and Win64 only.  4.0.0.0 removed the Delphi 10.2 project, and the `D_D103` to `D_D120` projects were deleted the same day.  The installer rows for Delphi 10.3 to 12 and the code compiled only for them were removed as well.  They are not supported.

- Delphi 13 Florence, 32-bit and 64-bit IDE.  Built and tested with Delphi 13.2.  Since 4.0.1 it is made to load into older Delphi 13 versions too, but has not been tried there.

For older Delphi versions, use V3 ( 3.28.47, the last release that has the 10.3 to 12 projects ), the original repository or the DelphiPraxis fork.

## Releases

https://github.com/ijbranch/DDevExtensionsV4/releases

For Delphi 2009 to 10.2, Andreas Hausladen's releases are at https://www.idefixpack.de/ddev

## How to install

1. Download `DDevExtensions-<version>.zip` from the [releases](#releases) and extract all of it into a folder of its own.
2. Close every Delphi IDE.
3. Start `DDevExtensionsReg.exe` from that folder, tick the IDEs and press **Install**.  The programs are not signed, so Windows may warn of an
   unknown publisher; if the zip came from the releases page, choose **More info**, then **Run anyway**.

This copies the files to `%APPDATA%\DDevExtensions`, the user guide included when it is beside the installer, and registers the expert DLLs in the
registry.  To update, do the same with the newer files: your settings are kept.

## How to uninstall

Close every Delphi IDE, start the same `DDevExtensionsReg.exe`, tick the IDEs and press **Uninstall**.  Your settings are kept.

## Reporting a problem

Report it at https://github.com/ijbranch/DDevExtensionsV4/issues, with all four numbers of the version and whether it was the 32-bit or the 64-bit IDE.  What
does not work in the 64-bit IDE is listed in [Users Guide.md](Users%20Guide.md), "The 64-bit IDE"; its last section helps with the usual problems.

## Compile

Run `build.bat`.  It builds CompileInterceptor, the installer and both Delphi 13 DLLs, each for its own platform, and packs them
with the help file.  It stops at the first step that fails: nothing is packed then, and the exit code is 1.  It needs Delphi 13
with its command-line compilers.  Packaging needs Windows 10 version 1803 or later ( see [Dependencies](#dependencies) ) and is skipped, with a notice, on an
older Windows.

Or open `D_D130\DDevExtensions.groupproj` in the IDE.  A build there makes one platform only, so build in this order:

| Project | Platforms |
|---|---|
| CompileInterceptorW | Win32 **and** Win64 |
| DDevExtensions | Win64 ( the plug-in for the 64-bit IDE ) first, **then** Win32 ( for the 32-bit IDE ): a clean Win64 build deletes the Win32 DLL |
| DDevExtensionsReg ( the installer ) | Win32 only |

Everything lands in `bin`.  To try your own build, close Delphi and run `bin\DDevExtensionsReg.exe`; to have the user guide installed with it, copy
`Help\User Guide.chm` there as `DDevExtensions-User-Guide.chm` first, as `build.bat` does.

Every project is built for an explicitly named platform, so a `.dproj` left saved on the wrong one
cannot change what the script produces. Delphi 13 is built twice, once for each IDE host:
`DDevExtensionsD130.dll` for `bin\bds.exe` and `DDevExtensionsD130x64.dll` for `bin64\bds.exe`. CompileInterceptor
is built for **both** bitnesses (`CompileInterceptorW.dll` and `CompileInterceptorWx64.dll`) because
it is loaded into the IDE process, and it is built **first**, since the `DDevExtensions` projects copy
it into `bin` from a pre-build event.

The installer is built for **Win32** on purpose: it reads the IDE's `RootDir` from
`HKLM\Software\Embarcadero\BDS\<n>`, which RAD Studio writes into the 32-bit registry view
(`WOW6432Node`), so a 64-bit build detects fewer IDEs.

The product version lives in `Source/version.inc` and in every configuration of `DDevExtensions.dproj` and
`DDevExtensionsReg.dproj`, which write it into the files with the build number they count.  A test compares them.
`build.bat` only reads it, and refuses to run when it finds none.

## Version History

**Version history, newest first.** `CHANGELOG.md` lists what changed for the people who use it.

Version 4.1.6 ( 2027-01-02 ) is the sixth public release, and holds the fixes of a review of the whole source.  Move Line/Block no longer tears folded code apart, and breakpoints stay with their lines.  DFM Link Guard sees two more ways a link is lost.  Start Parameters changes only the choice in a hand-written `.params` file.  Two IDEs, or two profiles, no longer undo each other's watch groups, path backups and created variables.  The rest is in `CHANGELOG.md`.

Version 4.1.5 ( 2027-01-01 ) is the fifth public release.  It stops two more false Missing Try/Finally warnings of the Code Quality Analyser: a variable declared without a type that takes an interface from a parameter or another variable, and a parameter of a nested routine with the name of a variable outside it.  It also repairs File Actions in the editor's right-click menu, which showed and ran the wrong command depending on the line of the cursor; that was added the same day, after the first publication.

Version 4.1.4 ( 2026-12-31 ) is the fourth public release.  It stops two more false Missing Try/Finally warnings of the Code Quality Analyser: a record declared inside a class, when another class has the same name, and a component created with an owner of any name or with an owner and more parameters.

Version 4.1.3 ( 2026-12-31 ) is the third public release.  It stops the Code Quality Analyser reporting records and interfaces of the libraries a project uses as objects without a clean-up, when their source can be found.

Version 4.1.2 ( 2026-12-30 ) is the second public release, and holds 4.0.1 and 4.1.1 too.  It stops the Code Quality Analyser reporting records as objects without a clean-up, and mends Reload Changed Files and Release Compiler Unit Cache.

Version 4.1.1 adds Tools > DDevExtensions > Copy Diagnostic Report: the facts a problem report needs, on the clipboard.

Version 4.0.1 fixes that DDevExtensions did not load into a Delphi 13 older than 13.2 ( "Entry Point Not Found" ).

Version 4.0.0 ( 2026-12-27 ) is the first formal release of version 4, and the first with its source.  It holds everything below.

Version 4.7.24 ( 2026-12-27 ) carries out a clean-sheet review of the whole plug-in.  The Uses Clause Manager no longer loses a comment behind a unit it moves, a window left minimised comes back when its menu item is chosen, the Find Unit and Component Selector hotkeys work in the code editor, one bad condition in a start-parameter file no longer hides the other sets, and the Bookmark Guide's preview opens when the mouse rests on an arrow.  The option to leave PixelsPerInch out of data modules is removed: Delphi 13 writes that value only when the file needs it.

Version 4.6.23 ( 2026-12-26 ) switches two checks of the Code Quality Analyser off by default, magic numbers and hard-coded strings: they were 98 of 100 findings and hid the rest.  Whoever has saved the analyser's options page keeps the choice made there.

Version 4.6.22 ( 2026-12-26 ) repairs what a last review of the whole plug-in found.  The most serious: cancelling a parallel build at the wrong moment could leave a project file empty or cut short; it is now put back.  The rest is wrong advice from the code checkers, paths offered for removal although their drive was only unplugged, and an old state saved by Create Backup.

Version 4.6.21 Beta ( 2026-12-25 ) repairs two things found in the last live checks: Parallel Build All built nothing when a package of the group was loaded in the IDE, and the Bookmark Guide's lower arrow was missing below folded code.

Version 4.6.20 Beta ( 2026-12-25 ) repairs three things found in a check of every window: the Console's toolbar buttons, which could be clicked only at the top of their captions, the font and access keys of the Code Quality Analyser window, and a cut-off note on the Code Style Checker options page.

Version 4.6.19 Beta ( 2026-12-25 ) follows an analysis of what a new user meets.  Messages now say why something did not happen: a build event's own error in Parallel Build All, an installer started from inside the zip, an option this Delphi does not allow.  Code Quality, Dead Code and DFM/PAS Consistency give fewer false results, the result windows work alike, and the texts say how to install, build, report a fault and switch a feature off.

Version 4.6.18 Beta ( 2026-12-25 ) is the result of a new review of every feature, button and menu item: about a hundred faults are fixed.  Among them: Set Versioninfo changed another project than the one shown; the Path Compactor replaced a variable such as `$(BDS)` by a fixed folder; the Unused Unit, Dead Code and Decirculariser windows advised removing code that is needed; a plain letter could become a shortcut for the whole IDE; saving the settings could undo what the other IDE had saved.  New: Parallel Build All can leave projects out of the EurekaLog step, and External Mod Monitor says when an open file is deleted on disk.

Version 4.5.17 Beta ( 2026-12-24 ) brings three features to the 64-bit IDE that worked only in the 32-bit one: the Find Unit / Use Unit window, the Start Parameters you choose in the toolbar, and Show All Inheritable Modules, which offers the frames of every package in the project group.  Closing Delphi no longer lets another plug-in's leftover work run in the middle of our own shutdown.

Version 4.4.17 Beta ( 2026-12-24 ) starts the Window Size Guides with a new list of 17 desktop sizes and new colours, writes new source for the Debug Visualizer Wizard, and rewrites the parts that still followed XE Plus Pack's or Plus Pack's text.  "Inherit from this Form" can no longer add the new form to another project.

Version 4.4.16 Beta ( 2026-12-24 ) writes the timer and the dockable window base anew; nothing looks or works differently.

Version 4.4.15 Beta ( 2026-12-24 ) ends the clean-sheet review: the findings rated low are fixed, or declined with a reason.  Among them: a library on a server that is off no longer counts as missing, the Path Sorter can restore a whole compaction, Visual Forms keeps the pictures of renamed forms, the TODO/FIXME Aggregator reads the IDE's own To-Do notes, Run in Console uses the chosen start parameters, and Auto-save After Compile saves once, when every project compiled.

Version 4.4.14 Beta ( 2026-12-24 ) fixes ten smaller faults of the clean-sheet review: the Path Compactor's undo could leave dead library paths, Use Unit lost a moved unit's path, a batch file could be mistaken for another one when run as Admin, a damaged backup history could replace a good one, File Cleaner deleted for good, the installer could report a success it did not have or leave no plug-in at all, and four messages were wrong or incomplete.

Version 4.4.13 Beta ( 2026-12-24 ) fixes two faults in running and debugging: Watch Property Groups kept old values after a change in Evaluate/Modify or a switch to another paused process, and in the 32-bit IDE the first run after repairing a `.params` file ignored the stored choice.

Version 4.4.12 Beta ( 2026-12-24 ) fixes three faults in how the plug-in lives in the IDE: a feature that cannot start is named and no longer holds up the others, an error behind a shortcut cannot block the keyboard, and in the 32-bit IDE our hooks leave another plug-in's hook on the same function in place.

Version 4.4.11 Beta ( 2026-12-24 ) fixes seven faults that made the code checkers wrong or misleading: the Empty Event Handler Detector listed handlers that must stay and missed others, a result opened after an edit landed on the wrong line, the Dependency Viewer and the DFM/PAS check could show a view that did not match their scan, External Mod Monitor did nothing for an extension typed without its dot, and the Code Quality and Code Style checkers misjudged interface variables and routines holding an anonymous method.

Version 4.4.10 Beta ( 2026-12-24 ) fixes three more from the review: Parallel Build All could run EurekaLog on an old exe and call it done, the Code Template Wizard dropped comments without a word when an edited template was saved under a new name, and files with very long paths could not be saved.

Version 4.4.9 Beta ( 2026-12-24 ) fixes three faults found by trying the review's suspicions in the IDE: Read Only on a project's source lost Project Options not yet saved, Set Versioninfo gave Debug and Release their own copies of version details they inherited, and the IDE Path Compactor refused Apply while a unit with "Options" in its name was active.

Version 4.4.8 Beta ( 2026-12-24 ) fixes six faults that could lose text or mislead: a Start Parameters entry with no name was emptied by the next pick, a `.params.local` holding only comments was deleted, a semicolon in a version text damaged the version keys, a full disk cost Compile Backup its last good copy, a backup you made yourself in the IDE Path Sorter could be removed by automatic ones, and the Unused Unit Detector reported a unit needed only for the values of an unnamed enumeration.

Version 4.4.7 Beta ( 2026-12-23 ) works around a fault of the 64-bit IDE, which could sometimes end with an access violation when closed while its palette icons were still loading.

Version 4.4.6 Beta ( 2026-12-23 ) finishes the 2026-12-22 review's findings ( with 4.4.4 and 4.4.5 ): among them a Code Style Checker list that no longer freezes the IDE, windows that close during a scan, version numbers that are checked before they are applied, and an installer that names an IDE it cannot offer.

Version 4.4.3 Beta ( 2026-12-23 ) makes F1 work in the Options dialog's list of pages too.

Version 4.3.3 Beta ( 2026-12-23 ) removes the option Disable Package Cache: Delphi 13 starts without that cache unless its own registry setting says otherwise.

Version 4.2.3 Beta ( 2026-12-23 ) opens the guide at the right section when F1 is pressed in one of our windows or options pages.

Version 4.1.3 Beta ( 2026-12-23 ) adds Tools > DDevExtensions > User Guide; the installer puts the guide beside the plug-in.

Version 4.0.3 Beta ( 2026-12-23 ) makes Disable Source Formatter hotkey and Disable Package Cache work in Delphi 13, where they had done nothing.

Version 4.0.2 Beta ( 2026-12-23 ) puts right what a full review found, among it a Console that could run an older command than the one typed, and a Dead Code Detector that listed the methods of imported COM interfaces.

Version 4.0.1 Beta ( 2026-12-23 ) shows which build is running: the DLLs carry their own build number, which was always 0.

Version 4.0.0 Beta ( 2026-12-22 ) renumbers V4 as 4.0.0 and marks it Beta until its public release.  Every development build listed below, from 4.0.0.0 to 4.28.16, is in it.

Version 4.28.16 puts the project's name in the Visual Forms window's caption, with a setting to leave it out.

Version 4.27.16 gives Visual Forms its own tab in the Messages view, with a setting for what it writes there: nothing, what went wrong, or also what it does.

Version 4.26.16 shows a larger picture of the form under the mouse while Ctrl is held, and a tip for each form, in the Visual Forms window.

Version 4.25.16 can ask, after you save a form, before Visual Forms takes its picture again ( off by default ).

Version 4.24.16 adds a toolbar and a status bar to the Visual Forms window ( the chosen form's picture state and the thumbnail size ), with Default Size, and menu items to hide either.

Version 4.23.16 adds Capture Form to the form designer's right-click menu, for the forms of the active project.

Version 4.22.16 adds Replace Picture ( a picture of your own, from the clipboard, kept in place of the form's ), Clear Replacements and Remove Visual Forms to the Visual Forms window.

Version 4.21.16 adds Copy Form, Print Form, Inherit from this Form and Show Open Forms to the Visual Forms window.

Version 4.20.16 gives Visual Forms an options page ( capture by itself or not, thumbnail size, zoom step, layout, pictures folder ) and a shortcut, Ctrl+Shift+F12, set on the Key Bindings page.

Version 4.19.16 lets the six code analysis windows be opened in the form designer again; only someone changing the plug-in notices.

Version 4.19.15 puts a data module's components in its Visual Forms picture.

Version 4.19.14 adds Visual Forms, a dockable window that shows the project's forms, frames and data modules as pictures.  The pictures are taken as you open and save forms, or of every form at once.

Version 4.18.14 ends an access violation at the start and close of the 32-bit IDE on computers with LMD DialogPack: Delphi frees LMD's "Construct A Dialog" menu item while it starts, and the next plug-in to register a shortcut, usually DDevExtensions, set the fault off.

Version 4.18.13 stops the Code Quality Analyser from freezing the IDE while it shows a large result, and puts right texts that were cut off or overlapped in the Unreachable Code Detector, the IDE Path Compactor, the IDE Path Sorter and the Find/Use Unit dialog.

Version 4.18.12 stops the Console from sometimes saying that a program is still running after `exit` when nothing is: Windows' own console host, caught while it was closing, was taken for one.

Version 4.18.11 is a correctness release that goes through every feature.  Edits to `uses` clauses ( Use Unit, Uses Clause Manager, Decirculariser ) are refused, with the reason, when they cannot be proved safe; the code-analysis windows give fewer false reports and say how many files they could not read; a hung EurekaLog step no longer blocks Parallel Build All; a compile backup left by a crash is never overwritten; files with unsaved changes are protected when a feature reloads, copies or replaces them; and the two IDEs now merge their settings setting by setting.  New is a sweep that removes the global atoms killed programs leave in Windows ( ported from the DelphiPraxis fork ).  The per-feature settings files of very old builds are no longer read.

Version 4.18.10 makes that shortcut check once, after every options page is saved, so moving a key from one page to another in one go no longer gives a false warning, and notes and check box captions on the options pages are no longer cut off.

Version 4.18.9 checks a shortcut set on any options page ( Key Bindings, Find Unit/Use Unit, Component Selector, Extended IDE Settings ) against every other DDevExtensions shortcut and warns when a changed key is already used; before, only Key Bindings checked, and only its own keys.  The Path Sorter now marks duplicates by the Path Compactor's rule, so `$(BDS)\source` and the same folder written out are duplicates in both.

Versions 4.17.7 and 4.17.8 come from a scan for duplicated code: six jobs each done in more than one place, where the copies had drifted apart, now have one implementation each ( opening a file at a line, saving a file safely, starting a child process in a job, expanding `$(NAME)` macros, reading compiler directives, turning a file's bytes into text ).  Bugs the drift had caused went with them: the settings file no longer saves a damaged byte back as a replacement character, the Unreachable Code Detector judges `{$IF}` conditions joined by `and` / `or`, and the Dependency Viewer finds an include written with a tab.

Version 4.17.6 makes Tools > DDevExtensions > Options reopen at the DDevExtensions page you last closed it on, across restarts: Delphi 13 forgets its own place in the Options tree when it restarts ( XE Plus Pack's Remember Options Tree State, for our pages ).

Version 4.16.6 groups the options pages by function: the 32 pages under Tools > Options > Third Party > DDevExtensions now sit in six groups ( Code Analysis, Editor, Forms, Build, Files, IDE ) instead of one flat list.

Version 4.15.6 brings Export Options: every DDevExtensions option exported to one zip file and imported from one, on its options page, the import kept until Delphi restarts so nothing in memory writes over it.  The Component Selector's settings moved from the registry into the settings file, so one file holds them all.

Version 4.14.6 brings Action Hints, finished from Plus Pack's draft of XE Plus Pack's Hints: the hint of a control bound to an IDE action shows the command in bold with its shortcut, the action's longer description and a note when the command is unavailable, in a hint window of its own.  It joins the IDE's hint event only when that event is shared, and frees its hint window before it can be unloaded.  Version 4.13.6 gave the Bookmark Guide's options page its description.

Version 4.13.5 brings Plus Pack's Bookmark Guide: arrows in a gutter column of its own on the editor's top and bottom rows when bookmarks lie off screen, and a preview of their code when the mouse rests on one, from which a click goes to the bookmark.  It shares one code-editor notifier with Method Separators, which drops a feature that raises and keeps calling the other.  Only the guide strip came over: Delphi 13 and Parnassus Bookmarks do the rest of XE Plus Pack's bookmark tools.

Version 4.12.5 brings Plus Pack's Console: cmd, Windows PowerShell or pwsh in a dockable IDE window ( View > Tool Windows > Console ), and Run > Run in Console, which makes the active project and runs it there with its Run Parameters.  The shell runs hidden in a Windows job that ends it and everything it started when you stop it or close the IDE.

Version 4.11.5 brings Plus Pack's Debug Visualizer Wizard: a seven-page wizard, from File > New > Other or Tools > DDevExtensions > Debugger > New Debug Visualizer, that generates a Delphi 13 debugger visualizer ( a value replacer, an external viewer with an optional docked frame, or both ) and a design-only package to install it, written all or none.

Version 4.10.4 brings Plus Pack's Watch Property Groups: a dockable window, saved in the IDE desktop, that shows the values of a named group of properties of one object while debugging, evaluated by DDevExtensions itself ( `IOTAThread.Evaluate` ) in its own list and again at each pause.  Groups are made, edited and deleted in the window ( the Modify Property Group dialog remembers its size ) and kept in DDevExtensions' settings file.  It opens from View > Debug Windows ( after Watches ) and from a new Debugger group under Tools > DDevExtensions; XE Plus Pack's Ctrl+Shift+W is CnPack's Create a Snapshot, so it has no default shortcut ( set one on the Key Bindings page ).  No debugger thread or process object is kept past the call that reads it, so the window survives a debug session ending while it evaluates.

Version 4.9.4 brings Plus Pack's Code Template Wizard: a four-page wizard ( Details, Code, Scripts, Summary ) that makes or edits an IDE code template, from File > New > Other, Edit > Edit Code Template ( an `.xml` in the editor ) or Tools > DDevExtensions > Files > New Code Template.  It installs straight into Delphi 13's `code_templates` folder or saves where you choose, never writing over another file unasked.

Version 4.8.4 groups the Tools > DDevExtensions submenu: **Code Analysis** ( Code Quality Analyser, Unused Unit Detector, Dead Code Detector, Unreachable Code Detector, Empty Event Handler Detector, DFM/PAS Consistency, Code Style Checker, TODO/FIXME Aggregator ), **Units** ( Dependency Viewer, Uses Clause Manager, Decirculariser ) and **Files** ( File Actions ), then Options... and About... at the bottom.  The groups always appear in that order, and a group whose tools are all switched off is not shown.  The options pages are unchanged.

Version 4.7.4 brings Plus Pack's File Actions, with XE Plus Pack's Copy File To that Plus Pack left out: a File Actions submenu on the Project Manager's right-click menu ( files, projects, folders ), on the editor tab's right-click menu, as a top-level File Actions menu after Component and under Tools > DDevExtensions.  Copy the file's name or folder, copy it to another folder ( asking before replacing anything ), open a command prompt or Explorer there, open it with another program or Notepad, send it and its associated files ( the `.dcu` of every platform and configuration too ) to the Recycle Bin, switch its read-only attribute, or run it, as Admin too.  Reload Files' Show in Explorer now uses the same code.

Version 4.6.4 brings Plus Pack's Activate Project: a Project > Activate Project menu with a list of the group's projects, an Alt+Tab-style Switch Project popup ( Ctrl+Alt+Shift+D, backwards Ctrl+Alt+Shift+B ) showing each project's picture, and Create Preview from Clipboard.  Switch Project for File now sets the active project the same way, by file name, and its option and Show Project for Active File's move to the new Projects options page, keeping their stored values.

Version 4.5.4 brings Plus Pack's Smart Desktop: a table on its own options page chooses the Startup, Editing and Debugging desktops Delphi opens with for 1, 2, 3 and 4 or more monitors, for a computer that is sometimes docked.  It takes effect the next time Delphi starts.

Version 4.4.4 wraps a long description under an options page's heading, which ran past the right edge of the page in the IDE's font.

Version 4.4.3 brings Plus Pack's Structure View collapse: a shortcut, set on the Key Bindings page ( none by default ), collapses the Structure View tree, and it can collapse by itself when the code editor becomes active, retrying after 1000 ms and 500 ms as XE Plus Pack did.  It has its own options page.

Version 4.3.3 brings Plus Pack's Form Mouse Scroll: the mouse wheel scrolls the form designer, up and down, or sideways with Shift or Ctrl held or the wheel tilted.  It is on by default and has its own options page.

Version 4.2.3 widens the Window Size Guides with Plus Pack's Resolution Selector: the list of sizes can be edited ( Add, Remove, 20 to start with ), the outlines take one colour or a colour each and a chosen line style, and the designed window's own size shows under its bottom-left corner.  The sizes chosen in 4.1.x carry over.

Version 4.1.3 releases the Key Bindings registration once and never by a stale index, so switching Key Bindings off cannot remove another expert's binding.  It also gives the options pages the IDE's default font again: in the IDE's Options dialog they took its larger one and clipped their captions.

Version 4.1.2 makes the search-bar-at-the-top tick box report a registry write it could not make, and show only what the IDE reads ( Plus Pack's IDE Tweaks way, kept on our page ).

Version 4.1.1 completes phase A of bringing Plus Pack in: every DDevExtensions options page is now in the IDE's own Tools > Options > Third Party > DDevExtensions ( our own dialog is retired ), the plug-in shuts down in named steps that all run, and its IDE notifiers are released once, never by a stale index.  It also fixes a leak of every project's Start Parameter list.

Version 4.0.0.0 starts V4 ( 3.28.47 was the last V3 release ).  It drops Delphi 10.2 and older: the `D_D102` project, the installer's rows for RAD Studio 2009 to 10.2, and the Old Palette, which only ever ran there, with the component-registration hooks only it needed.  Later the same day V4 was narrowed to Delphi 13 and later, Win32 and Win64 only; the 10.3 to 12 projects and the code only they compiled were removed.

Version 3.28.47 fixes an "Invalid pointer operation" when the 64-bit IDE closes with the Dependency Viewer ( or one of five other tool windows ) open.  3.28.46 fixed the text-file reader: bytes lost after a BOM, and a read limit that let one extra 4 KB block through.  3.28.45 added a tick box that puts the code editor's search bar at the top ( Tools > DDevExtensions > Options... > Extended IDE Settings ).  3.27.45 added Window Size Guides: dotted outlines of standard window sizes ( VGA, SVGA, XGA ... ) around the form being designed ( Tools > DDevExtensions > Options... > Form Designer; 1920 x 1080 and 14 other sizes can be ticked there ).

Version 3.26.45 makes Sort Projects in Group say an already-sorted group needs nothing before asking to reload it; 3.26.44 fixed an "Invalid pointer operation" box when the 32-bit IDE closes; 3.26.43 fixed Compile Backup, Compile Progress, Build Statistics, Parallel Build, IDE Path Sorter, Start Parameters and Set Versioninfo; 3.26.42 fixed Component Selector, File Selector, settings saving and project-group sorting; 3.26.41 fixed shared code (hooking, missed bursts of external changes, `$(Platform)` expansion, DFM reading errors); 3.26.40 fixed the Dependency Viewer (include files, cycle depths, CSV exports), the Excel export and File Cleaner; 3.26.39 fixed External Mod Monitor (settings out of range, folders created later, its tray icon) and IDE Path Compactor; 3.26.38 fixed the Dead Code, Code Quality and Code Style analysers and put the caret on the right column; 3.26.37 fixed the Pascal lexer and preprocessor and DFM Link Guard's collection links.

Version 3.26.34 makes the Uses Clause Manager, Decirculariser and TODO Aggregator honour their Enabled option and close safely mid-scan, lets the exports-database build be cancelled, lists custom TODO tags in the category filter and opens a tag at its own line, and fixes CSV escaping in two exports.

Version 3.26.33 makes Unused Unit read an open form from its designer, so a component added but not yet saved counts, and stops a busy clipboard raising an error into the IDE.

Version 3.26.32 stops the Uses Clause Manager moving units where the build breaks or the program quietly changes: a unit used only for an attribute (`[TestFixture]`) stays in the interface, a unit is moved up only when the interface really refers to it, and the exports database must belong to the active project.

Version 3.26.31 stops the Decirculariser offering to remove a uses entry it cannot judge: a helper, resource or old-style-initialisation unit, a unit with an included file or an unreadable form, and an RTL entry such as `System.Types` mistaken for a project unit of the same last name.  A form's links now count, and a removal leaves breakpoints and bookmarks alone.

Version 3.26.30 makes the External Mod Monitor load a file written just after the IDE saved it.

Version 3.26.29 has Parallel Build All expand macros such as `$(BDSCOMMONDIR)` in project output folders, as MSBuild does.

Version 3.26.28 makes the Start Parameter Manager say when the 64-bit IDE ignores its choice, has the Unused Unit Detector read the search path as the compiler does, and stops the Empty Event Handler Detector listing `Execute` handlers and handlers holding a comment.

Version 3.26.27 fixes five path-handling faults: External Mod Monitor dropped changes made during a compile or just after an IDE save, needed a restart to apply a new extension list, and could reload a project over unsaved Project Options; the IDE Path Compactor could empty a package output folder setting, and judged a macro by this IDE's value when the other IDE gives it another.  Version 3.26.26 fixed the Code Quality Analyser and the Code Style Checker against their most common false findings: a `raise` blamed on an earlier assignment, fields and `Result` reported as unprotected creations, prose comments reported as code, one-line `if`s adding up to "deep nesting", properties reported as fields, `string` fields never checked, and every correctly scoped unit name reported.  LongMethod now fires in a unit that declares a class, and the Dead Code Detector finds an include file through the search path instead of cutting its report down to private symbols.  Details: `CHANGELOG.md`.

Version 3.26.25 makes the 32-bit IDE's Ctrl+close kill call the IDE's own `TCustomForm.Close` instead of a copy of it ( Help.md now warns that the kill skips saving the desktop and options ), makes `DDevExtensions.DisabledFeatures=DSUFeatures` stop the package-cache patch too ( and log a routine it cannot find ), and makes DFM Link Guard look up its Messages tab on every warning, so closing the tab no longer loses the next one.  Details: `CHANGELOG.md`.

Version 3.26.24 makes **Set Versioninfo** store a project icon relative to the project folder ( it used the folder above ), and makes CompileInterceptor ( 1.5.2 ) rewind a unit before its fallback read after a failed plug-in, refuse to patch a compiler table whose slots are not code, and report an unsupported IDE outside `DllMain`.

Version 3.26.23 lets the 32-bit and 64-bit IDE save settings side by side without reverting each other ( each save writes only the features it changed and takes the rest from the file ), guards the Component Selector options page when the IDE has no toolbar for it, marks Replace "Use Unit..." as 32-bit IDE only, and stops the 32-bit IDE patching two RTL routines that nothing in Delphi 13 uses.  Details: `CHANGELOG.md`.

Version 3.26.22 fixes three features that failed in the 64-bit IDE ( the File Selector and Use Unit, Set Versioninfo on a project with an icon, and Ctrl+Alt+PgUp ), makes **Set Versioninfo** keep each build configuration's own values ( an Apply writes only its field, Increment adds to each configuration's own numbers ), opens the **IDE Path Sorter** in the stored order, and fixes the Start Parameters file format ( a misspelt attribute ) and Save As.  `Tools/CheckIdeImports` checks, after a RAD Studio update, that both DLLs still find every IDE function they import.  Details: `CHANGELOG.md`.

Version 3.26.18 adds the **DFM Link Guard**.  After every save of a form or data module it compares the `.dfm` with the file before the save, and when the save removed a link to a component of another module ( `DataSource = dmMain.dsCustomers` ) while that module was not loaded and the component still exists, it writes a warning on a "DFM Link Guard" tab of the Messages pane.  The IDE drops such links silently when it saves a form while the other module is not loaded; measured over 3,179 saved versions of forms, 19 links were lost that way and restored by hand later, one form's 11 bindings after a year.  It only warns: it never changes a file.  On by default; Options > DDevExtensions > Forms > DFM Link Guard.

Version 3.25.17 rewords the Parallel Build All progress window's title: "up to 8 at a time", since dependencies can hold the number below the limit, and "all 3 projects being processed" for a group no larger than the limit.

Version 3.25.16 adds **Parallel Build All**: with a project group open, the IDE's **Build All Projects** (and **Build All** on the group's right-click menu in the Project Manager) builds the group's projects several at a time, each in its own MSBuild process, instead of one after another.  Packages are built first and in dependency order, projects that share a DCU folder never build together, and a project that fails stops only the projects that depend on it.  On our 24-application group a Release Build All went from 145 seconds to 38 with eight at a time (209 to 53 with EurekaLog post-processing, which the feature runs itself on a Release build of a project that has a `.eof`, where EurekaLog is installed).  It is on by default and switched off in Options > DDevExtensions > Build > Parallel Build All, which gives the IDE's own one-at-a-time build back.  **Version caveat:** tested in the Delphi 13 IDE only (64-bit and 32-bit); in the 10.3 to 12 projects it has never been compiled or run.

Version 3.24.16 is the **2026-11-09 audit release**.  It adds **Remove Unused...** to the IDE Path Compactor, which deletes the variables the Compactor created that nothing refers to any more (it searches every IDE registry setting, the Windows user environment and every open project, and says plainly that closed projects were not searched).  It removes dead code no project compiled: the Project Settings manager, Compiler Enhancements, Step Into Skip, an orphan copy of FocusEditor, and the Project > "Set active build configuration" item, which had no action.  Options that cannot work on the 64-bit IDE are now disabled there with a hint (the Compilation page, the DSU hooks, Local Start Parameters), the Old Palette is not offered there, and the Build Statistics menu item is hidden there.  The analysis tools have Cancel Scan, read open units from the editor buffer (unsaved edits included) and never open a module; the Unused Unit Detector, which never reported anything, now reports and errs on "used"; the Dead Code Detector reports unused methods; and the Uses Clause Manager edits uses clauses entry by entry and refuses shapes it cannot edit safely.  Settings files are saved atomically, an unreadable one is moved to `.corrupt-<date-time>` with one warning, and a file that cannot be opened blocks saving for the session.  The library-path backup history moves to `LibraryPathBackups<ver>.v2.xml`, with a one-time read-only import of the old file.  See `CHANGELOG.md` for the full list of fixes.

Version 3.23.15 adds **Method Separators**: a faint dotted, dashed or solid line in the code editor above each top-level routine, type declaration and unit section, with a colour that follows the editor theme.  The idea comes from [Tulip Method Separators](https://github.com/SamerAssil/Tulip_Method_Separators) by Samer Assil; this is an independent implementation built on DDevExtensions' own Pascal lexer, with its analysis in an RTL-only `MethodSeparatorsCore` covered by 24 unit tests.  Options > DDevExtensions > Editor > Method Separators turns it on or off.  Tested on Delphi 13; built into the Delphi 11 and 12 projects too, untested there.

Version 3.22.15 fixes the IDE Path Compactor's **"Expanded after"** summary column, which was reporting a count of surviving entries rather than a character length: the local it measured was declared but never assigned, so every entry contributed 1. It now measures exactly as the "before" column does, less the entries being dropped. The same release extracts the Uses Clause Manager's analysis into an RTL-only `UsesClauseManagerCore` - matching `PathCompactorCore` and `ProjectGroupSorterCore` - and gives that feature its first 26 unit tests. The extraction is behaviour-preserving and the plugin's published interface is unchanged.

Version 3.22.14 removes the **directory-junction** feature from the IDE Path Compactor. A junction was the only measure that shortened the *expanded* path, but it was also the only permanent, machine-wide change the tool made - and it failed silently: when a library it pointed at was later updated into a new folder, the link kept resolving to the old install and everything compiled against stale files with no error. The safeguards built around it all depended on someone remembering why they existed. Macro substitution remains, and has the same exposure but fails visibly, because the variable is right there in the path list.

Version 3.22.13 fixes both the **IDE Path Sorter** and the **IDE Path Compactor** leaving their dialog open when the design-time package is unloaded. Each dialog is modeless and owned by the application, so it outlived the plugin that created it; unloading the package discarded the form's code while its window was still alive. Both now close their dialog before the plugin is freed. The Sorter had carried this since 3.8.0.

Version 3.22.12 fixes the **IDE Path Sorter** marking valid paths as invalid. Any entry whose macro could not be resolved - `$(BDSCatalogRepository)`, or any variable defined in the IDE's own Environment Variables list - was drawn blue as a missing directory, because `IDEUtils.ExpandDirMacros` replaces an unresolvable macro with an empty string rather than leaving it in place. The Sorter now uses the Path Compactor's expander, which leaves such a macro intact so the entry is correctly reported as unverifiable rather than missing.

Version 3.22.11 adds the **IDE Path Compactor** - a companion to the IDE Path Sorter that shortens the IDE's library path strings rather than reordering them. Tools > IDE Path Compactor analyses every selected platform and path type, proposes `$(NAME)` macro substitutions for directory prefixes that repeat across entries, offers directory junctions for over-long third-party prefixes, and reports duplicate, missing and undefined-macro entries. It reports **two** lengths before and after, because two different limits exist: the *stored* length is what triggers the IDE's "path too long" warning and is shortened by macros, while the *expanded* length is what constrains the `dcc32`/`dcc64` command line and is shortened only by a junction. Saving is scored against the stored text each entry actually holds, so an entry already written as `$(BDS)\source\rtl` is left alone instead of being re-expressed - and longer - under a newly invented variable. Accepted variables are written to both the 32-bit and 64-bit IDE macro-override keys, since the library path they resolve is shared between the two IDEs while those variable lists are not. Junction detection refuses the IDE's own installation tree. Nothing is written until Apply, every affected value is backed up first, and rollback uses the IDE Path Sorter's existing backup history. See Help.md for details.

Version 3.21.10 fixes an **editor access violation / dead keyboard in the 64-bit IDE**. When a Key Bindings shortcut fell through unhandled (e.g. plain `Home` mid-line, `Tab` with no block selected), the handler probed for a follow-on binding via the legacy `GetKeyBindingRec`/`GetNextBindingRec` ToolsAPI — which round-trips an x64 binding-list pointer through the 32-bit `TKeyBindingRec.Next` field and AVs inside the IDE's `Kbclient.FillBindingRec` (`Access violation in coreide370.bpl`), wedging all keyboard input until IDE restart. The probe is now Win32-only; on the 64-bit IDE unhandled keys use the built-in Home/Tab fallback directly, so another plugin partially bound to the same key is no longer chained there (the underlying defect is the 64-bit IDE's — reported to Embarcadero).

Version 3.21.9 adds **Sort Projects in Group** — a Tools-menu command that alphabetises the member projects of the currently open project group so they list in name order in the Project Manager. Because the IDE has no API for reordering group members and only reads the order from the `.groupproj` when the group is opened, the command saves the group, rewrites the `.groupproj` with the projects sorted (across the `<ItemGroup>`, the per-project `<Target>` blocks **and** the `Build`/`Clean`/`Make` `CallTarget` lists — the Project Manager order follows the latter), then closes and reopens the group and reselects the previously active project. A `.bak` is written first, a prompt confirms the reload, and it no-ops when the projects are already sorted. See Help.md for details.

Version 3.20.9 **restores the three "Do not store … into the DFM" Form Designer cleaners on the 64-bit IDE.** *Remove Explicit\**, *Remove PixelsPerInch* and *Remove TextHeight* were greyed out on the Win64 host because they installed via the 5-byte `JMP rel32` `CodeRedirect`, which is a deliberate no-op on x64. They are full-replacement hooks (their replacement `DefineProperties` never calls the original), so a new x64-safe primitive — `InstallFullReplaceHook` / `RemoveFullReplaceHook`, using a 14-byte absolute indirect jump — now drives them; the global `CodeRedirect` is left untouched so the chain-back hooks elsewhere stay correctly inactive on Win64. Verified live in the Delphi 13 Win64 IDE (Explicit\* and TextHeight strip on save). Note: *Remove PixelsPerInch* is only observable at non-96 DPI, because Delphi only streams `PixelsPerInch` when the design DPI differs from 96 — see Help.md.

Versions 3.17.7, 3.18.8 and 3.19.9 complete the **UI workflow audit** remediation — a systematic pass over every button and menu action across all feature modules for reliability, correctness and GITLAK coding-standards compliance. v3.17.7 addresses the High-severity findings, v3.18.8 the Medium, and v3.19.9 the Low. Highlights across the sweep:

- Project scans no longer abort on a single unreadable/malformed unit (per-module `try/except` isolation; a skipped-file count is surfaced).
- Editor navigation is hardened everywhere (`OpenModule` wrapped, `EditViewCount > 0` guards, `FileExists` checks, friendly "could not open" messages).
- Close-during-scan use-after-free is vetoed (`FScanning` guard) in every scanner that pumps the message queue.
- Option-page frames validate their `UserData` cast and nil-guard Load/Save.
- All CSV exports are RFC 4180-escaped; the Excel exporter avoids integer-overflow progress and never orphans a hidden Excel process.
- ToolsAPI access is nil/`Supports`-guarded rather than hard-cast (safer Win64 teardown); silently-swallowed exceptions now log via `OutputDebugString`.
- Correctness fixes including array-index magic-number detection, consistent dependency-cycle counts, deterministic priority/numeric sorts, Unicode-safe path handling, and accurate result-line navigation.

Version 3.17.6 **re-lands the Delphi 13.1 Win64 IDE build support on a clean baseline.** The initial v3.16.5 Win64 attempt was reverted because it destabilised the RAD Studio personality; v3.17.6 rebuilds the support incrementally with three root-cause access-violation fixes — IDE-notifier registration, compile-interceptor unregister, and native progress-form teardown — all gated or made symmetric for the 64-bit host. The `%APPDATA%\DDevExtensions\Win64Shutdown.log` diagnostic attributes any teardown exception to the responsible step (silent on clean shutdown). v3.17.6 also begins the **UI workflow audit** remediation, fixing the one Critical and the first High-severity finding (Win64 pointer-truncation AVs from `Integer(...)` tag round-trips, corrected to `NativeInt`).

Version 3.16.5 adds **Delphi 13.1 Win64 IDE build support**. The same source tree now produces `DDevExtensionsD130.dll` for the 32-bit IDE host (`bin\bds.exe`) and `DDevExtensionsD130x64.dll` for the 64-bit RAD Studio personality (`bin64\bds.exe`). The 64-bit Delphi-only IDE personality does not exist — only RAD Studio ships a 64-bit host. The 32-bit IDE build is unchanged. The installer detects both bitness hosts under the shared `Embarcadero\BDS\37.0` registry key and registers each under the correct `Experts` / `Experts x64` subkey. A small set of features rely on x86 inline asm or 5-byte JMP-rel32 hooks that don't port to Win64 and are inactive on the 64-bit host — see Help.md for the list. A diagnostic log at `%APPDATA%\DDevExtensions\Win64Shutdown.log` captures any plug-in teardown exception attributed to the responsible step (silent on clean shutdown).

> **Note:** v3.16.5 was built and tested only in the Delphi 13.1 64-bit RAD Studio personality. Delphi 10.2 – 11 do not ship a 64-bit IDE host and keep the 32-bit build only. **Delphi 12 does have one** — RAD Studio 12.2 added `bin64\bds.exe` as an opt-in preview — and a `DDevExtensionsD120x64.dll` is built for it as of 2026-09-19, but it is **untested**: no Delphi 12 installation was available to compile or run it against. Treat it as provisional and report what you find.

Version 3.15.5 makes the **Section Toggle** and **Move Line/Block** shortcuts fully user-configurable. Previously both features hard-coded their keys — Section Toggle in particular bound itself to **Ctrl+Shift+Up/Down** (Delphi's native "jump between declaration and implementation body") and was on by default, silently shadowing a core IDE shortcut. The Key Bindings options page now exposes four `THotKey` editors so each direction can be reassigned independently. Section Toggle now defaults to **off** with blank keys so the IDE's native Ctrl+Shift+Up/Down navigation is preserved; users can opt in and pick any chord. Move Line/Block defaults preserve the traditional Ctrl+Shift+Alt+Up/Down.

Version 3.14.5 adds **Graphviz DOT export** to the **Dependency Viewer**. The "Export Graph..." button appears when Graphviz is detected on the system (download from https://graphviz.org/download/). After scanning a project, click "Export Graph..." to export a dependency diagram rendered as PNG. Project units are shown as green nodes, external/RTL units as blue, with solid edges for interface dependencies and dashed edges for implementation dependencies. Units involved in circular references are highlighted with red borders.

Version 3.13.5 adds a **project load grace period** to the **External Mod Monitor**. When a project group is loaded, the IDE normalises/rewrites `.dproj` files, which previously triggered spurious "Files Refreshed" notifications. File change events arriving within the configurable grace period (default 3 seconds) after project load are now silently discarded.

Version 3.13.4 also adds **Windows balloon notifications** to the **External Mod Monitor**. When externally modified files are refreshed, a notification shows which files were updated. Configurable via Options (enabled by default).

Version 3.13.4 enhances the **IDE Path Sorter** with **platform category filter checkboxes**. When many platforms are installed, the Platform dropdown can be filtered by category (Windows, Android, iOS, ARM, macOS, Linux). An "All" checkbox shows all platforms at once. Only categories with installed platforms appear. Checkbox selections persist across sessions.

Version 3.12.4 adds the **External Mod Monitor** — real-time detection of externally modified files. The Delphi IDE normally only detects external changes when it regains focus. This feature monitors project directories using the Windows `ReadDirectoryChangesW` API and silently refreshes modified files in the IDE within ~200ms, without any external dependencies. Files with unsaved editor changes are never overwritten, and monitoring is automatically suppressed during compilation. Configurable via Tools > DDevExtensions > Options > External Mod Monitor (enabled by default).

Version 3.10.3 adds an **About dialog** to the DDevExtensions submenu. "About..." appears as the last item in the menu and displays the plugin name, version, copyright information, and contributors. The dialog is built programmatically using native VCL components and closes with OK or Escape.

Version 3.9.3 fixes the **compile progress bar position** at non-100% display scaling. The reference panel lookup was updated from `pnErrors` to `pnHints` to match the Delphi 12+/13 IDE compile progress dialog layout. DPI scaling (`ScaleForPPI`) and dynamic height (`TotalLines.Height div 2`) are restored, so the progress bar now positions and sizes correctly at all DPI settings (100%, 125%, 150%, etc.).

Version 3.9.2 fixes a bug in the **Options dialog** that prevented it from operating correctly.

Version 3.9.1 enhances the **IDE Path Sorter** with path loss detection and diagnostics:

- Moved to Tools menu (below Build Tools...) for easier access
- Path counts displayed in panel labels (e.g., "Original Paths: 73", "Working Panel: 73")
- Deleted entry counter tracks manual deletions and compares against actual difference
- Mismatch warning if deleted count differs from expected (indicates unexpected path loss)
- Visual highlighting of paths in the original panel that are missing from the working panel (pink background, maroon bold text)
- "Show Missing Paths..." context menu option to list all paths missing from the working panel
- Resizable Original Panel width via horizontal splitter between panels
- Form position, size, and panel width preserved between sessions
- Fixed potential issue where duplicate paths could be lost during sorting

Version 3.8.0 adds the **IDE Path Sorter** (formerly Library Path Sorter) - a tool to manage and organize Delphi IDE library paths:

- Sort library paths alphabetically in a working panel
- Support for all path types: Library Path, Browsing Path, Debug DCU Path, HPP Output Directory, Namespace Prefixes, Package DCP/DPL Output, and Translated paths
- Support for all platforms (Win32, Win64, etc.)
- Dual-panel interface: read-only original paths and editable working panel
- Manual reordering via Up/Down/Top/Bottom buttons or drag-and-drop
- Delete entries via right-click context menu
- Duplicate path detection with red highlighting
- Click working panel entry to highlight all matching entries in original panel
- Automatic backup before applying changes
- Backup history with restore and delete capabilities
- Access via Tools → "IDE Path Sorter..." (below Build Tools...)

Version 3.7.0 adds two major enhancements to the Code Style Checker and Compiler Progress features:

**Code Style Checker Anti-Pattern Detection:**
- Empty Finally Blocks - detects `finally` blocks with no statements
- Nested With Statements - detects `with` statements nested more than one level deep
- Deep Nesting - detects control flow (if/for/while/try) exceeding a configurable depth threshold (default: 4)
- Long Methods - detects methods exceeding a configurable line count (default: 100 lines)
- Long Parameter Lists - detects methods with too many parameters (default: 6)

All anti-pattern checks are individually configurable with customizable thresholds.

**Compiler Progress Style Check Integration:**
- New option to automatically run Code Style Checker after successful compilation
- New "Style Issues" tab in Build Statistics dialog showing all style violations from the last compile
- Full sorting, filtering by category (Naming Convention vs Anti-Pattern), navigation, copy, and export functionality

Version 3.6.2 removes dead CodeSite logging code from `RemovePixelsPerInchProperty.pas` (commented-out uses clause and unused conditional block).

Version 3.6.1 fixes a compilation error in Delphi 10.2-10.4 where the Remove PixelsPerInch Property feature would fail to compile because `ReadPixelsPerInch`/`WritePixelsPerInch` methods were introduced in Delphi 11. The feature now works in all supported Delphi versions - in Delphi 10.2-10.4, it reads and discards the PixelsPerInch property from DFM files created in Delphi 11+, allowing cross-version compatibility.

Version 3.6.0 enhances the Dependency Viewer with two new features: Export Circular References (export circular reference analysis to CSV or TXT files for external review) and Layer Violation Detection (define architectural layers with pattern-based unit matching and detect forbidden cross-layer dependencies).

Version 3.6.0 adds two new Code Style Checker rules (Variable Type Prefix Rules and Unit Scope Names) plus the Code Quality Analyser - a unified tool that detects common code quality issues including magic numbers, hardcoded strings, commented-out code, empty except blocks, catch-all exception handlers, missing try/finally patterns, and potential memory leaks. All detectors are configurable with whitelists and thresholds.

Version 3.5.2 fixes multiple Code Style Checker bugs: field detection now works correctly, method names and parameters are no longer incorrectly flagged as fields, return types and case labels are no longer flagged as parameters, and line number navigation is now accurate. All feature dialogs are now non-modal and open at screen center.

Version 3.5.1 fixes bugs in the Dead Code Detector, Code Style Checker, and Empty Event Handler Detector. The field detection tools now correctly skip the implicit published section of forms (VCL components) and only check fields after an explicit private/protected keyword. The Empty Event Handler Detector now requires event suffixes at the end of method names and correctly detects case/try statements as non-empty. The DDevExtensions submenu has been reordered by workflow (dependency analysis → code quality → style/consistency).

Version 3.5 enhances the Dependency Viewer with conditional compilation support - reads project defines and evaluates `{$IFDEF}`, `{$IFNDEF}`, `{$IF Defined(...)}` blocks to exclude inactive code from analysis, eliminating false positive circular references in multi-app codebases with shared units.

Version 3.4.1 adds three new features: Interface/Implementation Section Toggle (Ctrl+Shift+Up/Down keyboard shortcut), Empty Event Handler Detector (finds event handlers with empty bodies), and DFM/PAS Consistency Checker (detects mismatches between DFM components and PAS field declarations).

Version 3.4 adds the Smart Uses Clause Manager - automatically analyzes which symbols from each unit are used in the interface vs implementation sections, then recommends or applies changes to move units to their optimal uses clause location.

Version 3.3.1 adds the Unreachable Code Detector - a new tool that finds code that can never execute, such as statements after Exit, Raise, Break, Continue, Halt, or Abort calls.

Version 3.3.0 enhances the Dependency Viewer with reverse dependency view ("Used By" mode), dependency depth indicators, improved circular reference analysis showing interface/implementation links with click-to-highlight and double-click-to-open functionality, and a new Impact Analysis panel that shows direct/transitive dependents with risk scoring when you select a unit.

Version 3.2 adds two Form Designer options to prevent PixelsPerInch and TextHeight properties from being saved to DFM files, eliminating phantom changes caused by different DPI settings and font rendering across developer machines.

Version 3.1 adds code metrics (LOC and Cyclomatic Complexity) to the Build Statistics feature, plus three new code quality tools: TODO/FIXME Aggregator, Code Style Checker, and Dead Code Detector.

Version 3.0 was set to clearly break from the old version 2.88. 

> **Note:** DDevExtensions V4 supports Delphi 13 and later, in both the 32-bit IDE (`bin\bds.exe`) and the 64-bit IDE (`bin64\bds.exe`), verified in the Delphi 13 RAD Studio personality. A subset of features that depend on x86 asm / 5-byte JMP hooks are inactive on the 64-bit IDE; Help.md "64-bit IDE Host Notice" lists them.

## Dependencies

**To use it: RAD Studio, and nothing else.** The shipped DLL requires only the `rtl`, `vcl` and
`designide` packages. Everything it needs beyond the RTL and VCL is the IDE's own design-time API -
`ToolsAPI`, `PlatformAPI`, `PaletteAPI`, `StructureViewAPI`, `DesignIntf`, `DesignEditors` - which
ships with Delphi. There is no third-party library to install.

**To build the tests:** four public libraries; `DDevExtUnitTests/README.md` names them and where to put them.  None of these reach the product DLL.

**To package a release**, `build.bat` writes `Release\<version>\DDevExtensions-<version>.zip` with `tar.exe`, which is part of Windows:

| Windows | `tar.exe` |
|---|---|
| Windows 11, every version | yes |
| Windows 10 version 1803 ( April 2018 ) or later | yes |
| Windows Server 2019 or later | yes |
| Windows 10 before 1803, Windows 8.1, Windows 7, Windows Server 2016 or earlier | no |

Where it is missing, packaging is skipped with a notice and the build does not fail; the files are in `bin`.  It is needed only to pack:
not to compile, install or use DDevExtensions, and the zip opens on any Windows.

### EurekaLog: not needed to build, install or use

DDevExtensions links no EurekaLog and asks for none:

- **The two plug-in DLLs and the compile interceptor** have no EurekaLog unit, define or `.eof` file.  Anyone can build
  and use them with a plain Delphi 13.
- **The test suite** links none either.  Its project file defines `EUREKALOG`, but the `.dpr` undefines it before the
  only block that names a EurekaLog unit, so the suite builds without EurekaLog installed.
- **Parallel Build All** can run EurekaLog's `ecc32` on a project of yours that uses EurekaLog ( it has a `.eof` ).  With
  no EurekaLog installed it builds the project and says so in the Messages view.
- **In development** the maintainer's IDE has EurekaLog-built packages of other libraries loaded, so a fault in that
  IDE is shown in a EurekaLog box and the source comments say a defect is "left for EurekaLog to report".  In an IDE
  without EurekaLog the same fault is shown by the IDE's own error box: nothing is lost but the call stack.

### Not dependencies, despite appearances

One conditional branch references a unit that is **never compiled**, because the define guarding it is
not set anywhere in this repository. Searching the source will find the name; it is dormant, and the
product does not need the unit:

| Reference | Guarded by | In |
|---|---|---|
| `SimpleRtl.Containers` | `{$IFDEF CMD_COMPILER}` | `Source/Shared/ImportHooking.pas` |

### Third-party code included

`Source/Shared/ImportHooking.pas` is derived from **`JclPeImage.pas`** of the JEDI Code Library and
came under the **Mozilla Public License 1.1**, as its file header records; see [Licence](#licence). Initial developer Petr
Vones; see the header for the full contributor list. The code is vendored, not linked - the JCL
itself is not required to build or run DDevExtensions.

Each unit below keeps its original licence header.  All are vendored, not linked.  The DUnitX suite's `.dpr` names EurekaLog's `EExtraExceptionInfo` unit in a block that is never compiled; the unit is not in this repository, because EurekaLog's licence forbids distributing its source.

| Unit | Derived from | Original author(s) | Licence |
|---|---|---|---|
| `Source/Shared/ImportHooking.pas` | `JclPeImage.pas`, [JEDI Code Library](https://github.com/project-jedi/jcl) | Petr Vones and the JCL contributors | MPL 1.1, used here under MPL 2.0 |
| `Source/Shared/IDE/UnitVersionInfo.pas` | `unitVersionInfo.pas`, mrExperts | Miha Remec; contributors Collin Wilson, Primoz Gabrijelcic, Khaled Shagrouni, Eric Pascual, Larry Steeger | MPL 1.1, used here under MPL 2.0 |
| `Source/DSUFeatures/VclAtomSweepCore.pas`, `VclAtomSweep.pas`, `CleanupDebuggeeAtoms.pas` ( Extended IDE Settings page ) | `VclAtomSweep.pas` and `CleanupDebuggeeAtoms.pas`, commit `8866a6e` of the [DelphiPraxis fork](https://github.com/DelphiPraxis/DDevExtensions): which atoms the VCL leaves, the snapshots of what is alive, the address check for reused thread ids, the sweep after a debug session.  Written anew from it, with stricter rules, FireMonkey's atoms and a background sweep | TetzkatLipHoka | MPL 2.0, as the DelphiPraxis fork |

### Ideas credited

Some features re-implement an idea first published by another project.  No source written by the authors named
here is included; the credit is for the idea.

For the rows that name XE Plus Pack or Plus Pack: ideas from XE Plus Pack ( Jeremy North, JED Software ) and Plus Pack ( Dave Nottage,
Delphi Worlds ); code written by Ian Branch and Claude Code.  Some of it was written for Plus Pack first, in the units whose names begin
with `PP.`, and moved here.

| Feature | Inspired by | Author | Licence |
|---|---|---|---|
| Method Separators | [Tulip Method Separators](https://github.com/SamerAssil/Tulip_Method_Separators) | Samer Assil | MIT |
| External Mod Monitor | [VSoft.ExternalModDetector](https://github.com/VSoftTechnologies/VSoft.ExternalModDetector) | VSoft Technologies | Apache 2.0 |
| Window Size Guides ( Form Designer ) | XE Plus Pack's Resolution Selector; since 4.2.3 on code written for Plus Pack first ( `PP.ResolutionSettings`, `PP.ResolutionDialogs`, `PP.AddIn.ResolutionSelector` ), whose settings, rules and dialogs became `SizeGuideSettings` and `SizeGuideDialogs` | JED Software ( Jeremy North ); code Ian Branch, Claude Code | Proprietary ( idea only ) |
| Interval timer ( `IntervalTimer` ) and dockable window base ( `IdeDockableWindow` ); until 4.4.15 V4 carried Biota's own `Biota.Timer` and `Biota.CustomDockableForm`, since 4.4.16 they are written anew from their callers and tests | Biota's `TBiotaTimer` and `TCustomDockableForm` ( Plus Pack ) | Delphi Worlds ( Dave Nottage ); code Ian Branch, Claude Code | Proprietary ( idea only ) |
| IDE registration lifetime ( `IndexedLifetime`, used by the IDE notifier ) | Biota's `TNotifierLifetime` ( Plus Pack ) | Delphi Worlds ( Dave Nottage ) | Proprietary ( idea only ) |
| Options pages under Tools > Options > Third Party > DDevExtensions, in groups since 4.16.6 ( `DDevExtOptionsPages`, `TreePageOptionsSlot`, `OptionsPageGroups` ) | XE Plus Pack's options installer, and Plus Pack's `Biota.NTAAddInOptions` / `Biota.OptionsFrameSlot` | JED Software ( Jeremy North ); Delphi Worlds ( Dave Nottage ) | Proprietary ( idea only ) |
| Shutdown in named steps, every step run and the first failure re-raised ( `TeardownSteps`, used by the loader ) | Biota's add-in registry ( Plus Pack ), with the shutdown loop we wrote for it | Delphi Worlds ( Dave Nottage ) | Proprietary ( idea only ) |
| Form Mouse Scroll ( `FormMouseScroll`, `FormWheelScroll` ) | XE Plus Pack's Mouse Scroll Form Designer; since 4.3.3 on code written for Plus Pack first ( `PP.AddIn.FormMouseScroll`, `PP.FormWheelScroll` ) | JED Software ( Jeremy North ); code Ian Branch, Claude Code | Proprietary ( idea only ) |
| Smart Desktop ( `SmartDesktop`, `SmartDesktopCore` ) | XE Plus Pack's Smart Desktops ( desktops chosen by the number of monitors ); since 4.5.4 on code written for Plus Pack first ( `PP.AddIn.SmartDesktop`, `PP.DesktopSettings` ), its drag-and-drop lists replaced by a table | JED Software ( Jeremy North ); code Ian Branch, Claude Code | Proprietary ( idea only ) |
| Activate Project ( `ActivateProject`, `ActivateProjectCore`, `ActivateProjectViews`, `ProjectActivation` ) | XE Plus Pack's Activate Project add-in ( the project list, the Alt+Tab-style switcher, per-project pictures, preview from the clipboard ); since 4.6.4 on code written for Plus Pack first ( `PP.AddIn.ActivateProject`, `PP.ActivateProjectViews`, `PP.ActivateProjectSettings`, `PP.NTAAddInOptions.ActivateProject` ), its settings moved to DDevExtensions' XML store and its shortcuts to the Key Bindings page | JED Software ( Jeremy North ); code Ian Branch, Claude Code | Proprietary ( idea only ) |
| File Actions ( `FileActions`, `FileActionsCore`, `FileActionsMenuAction`, `FileActionsShell`, `FrmeOptionPageFileActions` ) | XE Plus Pack's File Actions add-in ( the commands on a file in the Project Manager, the editor tab and its own menu; associate files on delete ); since 4.7.4 on code written for Plus Pack first ( `PP.AddIn.FileActions`, `PP.FileActions`, `PP.FileActionsShell`, `PP.NTAAddInOptions.FileActions` ), its settings moved to DDevExtensions' XML store; Copy File To re-implemented from XE Plus Pack's behaviour ( folder picker, copy, offer to open ), no code taken | JED Software ( Jeremy North ); code Ian Branch, Claude Code | Proprietary ( idea only ) |
| Code Template Wizard ( `CodeTemplateWizard`, `CodeTemplateCore`, `CodeTemplateViews` ) | XE Plus Pack's Code Template Wizard ( the gallery item, Edit Code Template, the four-page wizard, points, scripts, install to the IDE's folder ); since 4.9.4 on code written for Plus Pack first ( `PP.AddIn.CodeTemplateWizard`, `PP.CodeTemplate`, `PP.CodeTemplateViews` ), its remembered details moved from the registry to DDevExtensions' settings file | JED Software ( Jeremy North ); code Ian Branch, Claude Code | Proprietary ( idea only ) |
| Watch Property Groups ( `WatchPropertyGroups`, `WatchPropertyGroupsCore`, `WatchPropertyGroupsViews` ) | XE Plus Pack's Watch Property Groups ( named groups of properties watched on one object, the Modify Property Group dialog ); since 4.10.4 on code written for Plus Pack first ( `PP.AddIn.WatchPropertyGroups`, `PP.WatchPropertyGroups`, `PP.WatchPropertyGroupsViews` ), which evaluates in its own window rather than through the IDE's Add Watch dialog; its groups moved from the registry to DDevExtensions' settings file | JED Software ( Jeremy North ); code Ian Branch, Claude Code | Proprietary ( idea only ) |
| Bookmark Guide ( `BookmarkGuideFeature`, `BookmarkGuideCore`, `BookmarkGuideViews`, `FrmeOptionPageBookmarkGuide` ) | XE Plus Pack's Bookmark Guide ( the guide strip: arrows for bookmarks off screen, a preview, go to the one chosen ); since 4.13.5 on code written for Plus Pack first ( `PP.AddIn.BookmarkGuide`, `PP.BookmarkGuide`, `PP.BookmarkGuideViews`, `PP.NTAAddInOptions.BookmarkGuide` ), its settings moved to DDevExtensions' XML store | JED Software ( Jeremy North ); code Ian Branch, Claude Code | Proprietary ( idea only ) |
| Export Options ( `SettingsTransfer`, `SettingsTransferCore`, `FrmeOptionPageSettingsTransfer` ) | XE Plus Pack's Export Options ( export and import of settings to one file ); since 4.15.6 re-scoped to DDevExtensions' own options, written anew | JED Software ( Jeremy North ); code Ian Branch, Claude Code | Proprietary ( idea only ) |
| Options reopen at the page last opened ( `OptionsPageGroups.OptionsPageToOpen`, `DDevExtOptionsPages` ) | XE Plus Pack's Remember Options Tree State ( kept the Tools > Options tree as it was left ) | JED Software ( Jeremy North ) | Proprietary ( idea only ) |
| Action Hints ( `ActionHintsFeature`, `ActionHintsCore`, `ActionHintsViews`, `FrmeOptionPageActionHints` ) | XE Plus Pack's Hints ( HelpTipsIDE: rich tips for controls bound to an IDE action ); since 4.14.6 finished from a draft written for Plus Pack ( `PP.ActionHints` ), without ScreenTips or `idehelptips.xml` | JED Software ( Jeremy North ); code Ian Branch, Claude Code | Proprietary ( idea only ) |
| Console ( `ConsoleFeature`, `ConsoleCore`, `ConsoleViews`, `FrmeOptionPageConsole` ) | XE Plus Pack's ConsoleIDE ( a console window in the IDE, Run in Console ); since 4.12.5 on code written for Plus Pack first ( `PP.AddIn.Console`, `PP.ConsoleSession`, `PP.ConsoleSettings`, `PP.ConsoleViews` ) | JED Software ( Jeremy North ); code Ian Branch, Claude Code | Proprietary ( idea only ) |
| Debug Visualizer Wizard ( `DebugVisualizerWizard`, `DebugVisualizerCore`, `DebugVisualizerViews` ) | XE Plus Pack's Debug Visualizer Wizard; since 4.11.5 on code written for Plus Pack first ( `PP.AddIn.DebugVisualizerWizard`, `PP.DebugVisualizer`, `PP.DebugVisualizerViews` ), the generated source written anew in 4.4.17 from Embarcadero's visualizer samples | JED Software ( Jeremy North ); code Ian Branch, Claude Code | Proprietary ( idea only ) |
| Structure View collapse ( `StructureViewCollapse`, `StructureViewCollapseCore` ) | XE Plus Pack's Structure View add-in ( its two auto-collapse timers, designer-context reset and source-editor guard ); since 4.4.3 on code written for Plus Pack first ( `PP.AddIn.StructureView`, `PP.StructureViewSettings` ) | JED Software ( Jeremy North ); code Ian Branch, Claude Code | Proprietary ( idea only ) |
| Visual Forms ( `VisualFormsCore`, `VisualFormsPicture`, `VisualFormsViews`, `VisualFormsFeature` ) | XE Plus Pack's Visual Forms ( a window of thumbnails of the project's forms ), written anew for the plain VCL | JED Software ( Jeremy North ); code Ian Branch, Claude Code | Proprietary ( idea only ) |
| Search bar at the top ( `TopSearchBarSetting`, Extended IDE Settings page ) | XE Plus Pack's IDE Tweaks "Show search panel at top", and Plus Pack's `PP.IDETweaksSettings` | JED Software ( Jeremy North ) | Proprietary ( idea only ) |
| DFM parser's value scanner ( `gllDelphiDFMParser` ), `Tools/DfmNoiseMeasure` | [delphi-dfm-noise-filter](https://github.com/cesarliws/delphi-dfm-noise-filter) | Cesar Romero | MIT |


## Licence

DDevExtensions is published under the **Mozilla Public License, version 2.0** ( `LICENSE` ), like Andreas Hausladen's original and the DelphiPraxis fork it builds on.  It covers every source file here.  You may use, change and pass on the plug-in, also in a commercial product; if you pass on a changed file of ours, its source must be offered under the same licence.

Two units came from other projects under version 1.1, `ImportHooking.pas` and `UnitVersionInfo.pas`.  They are used here under version 2.0, as section 6.2 of version 1.1 allows, and keep their original notices.  One thing carries over from 1.1, and both files say it: they are "Incompatible With Secondary Licenses", so they may not be relicensed under the GPL.

## Source Structure

```
DDevExtensions/
├── README.md                      # This file
├── CHANGELOG.md                   # Record of every change
├── LICENSE                        # Mozilla Public License 2.0
├── Users Guide.md                 # For users: every feature, its options, what to do when something looks wrong
├── Help/                          # User Guide.chm, and genhelp.py that builds it from Users Guide.md ( pictures in Help/Images/, taken on the sample project Help/SampleApp/ )
├── Help.md                        # For developers: how each feature works inside, settings, architecture
├── .gitignore                     # Git ignore rules
│
├── build.bat                      # Build script
├── clean.bat                      # Clean script
│
├── bin/                           # Build output, that of the test suite too
│   ├── DDevExtensionsD130.dll    # Extension DLL (Win32 IDE host)
│   ├── DDevExtensionsD130x64.dll # Extension DLL (Win64 IDE host)
│   ├── DDevExtensionsReg.exe     # Installer
│   ├── CompileInterceptorW.dll
│   └── CompileInterceptorWx64.dll
│
├── D_D130/                        # Delphi 13.0 Florence project
│   ├── DDevExtensions.dpr
│   ├── DDevExtensions.dproj
│   ├── DDevExtensions.groupproj
│   └── lib/                   # Compiled DCU files
│
├── Installer/                     # Installer project
│   ├── DDevExtensionsReg.dpr
│   ├── DDevExtensionsReg.dproj
│   ├── InstallSteps.pas          # The file and registry steps, tested
│   └── Main.pas/.dfm
│
├── Source/                        # Main source code
│   ├── Main.pas               # Main plugin registration; shutdown as named steps ( TeardownSteps )
│   ├── RegisterPlugins.pas    # Plugin registration
│   ├── MenuGroups.pas         # The groups of the DDevExtensions submenu, and the guard for an item in an IDE menu (tested)
│   ├── MenuIcons.pas/.rc/.res  # The icons of our items in the Tools menu, drawn by Tools/MenuIcons (tested)
│   ├── StartupNotices.pas     # Keeps start-up messages until the IDE is up (tested)
│   ├── DiagnosticReport.pas   # The text of the diagnostic report, without paths and names (tested)
│   ├── DiagnosticCommand.pas  # Copy Diagnostic Report: collects the facts from the running IDE
│   ├── FeatureLoaders.pas     # Starts the features; names those that cannot start (tested)
│   ├── ActivateProject/       # Activate Project, Switch Project and the Projects page
│   │   ├── ActivateProject.pas           # The feature: menu, key binding, commands
│   │   ├── ActivateProjectCore.pas       # IDE-free rules: settings, selection, picture lookup, layout, keys (tested)
│   │   ├── ActivateProjectViews.pas      # Switch popup, project list, preview dialog, picture loading (tested)
│   │   ├── ProjectActivation.pas         # The one way to list the group's projects and set the active one
│   │   └── FrmeOptionPageProjects.pas/.dfm
│   │
│   ├── FeatureSwitches.pas    # DDevExtensions.DisabledFeatures parsing (tested)
│   ├── PluginConfig.pas       # Configuration base class
│   ├── PluginConfigCore.pas   # Settings-file load retry, quarantine, merge per setting (tested)
│   ├── SettingsDocument.pas   # The shared settings file and the streaming of a feature's properties (tested)
│   ├── AppConsts.pas          # Application constants
│   ├── EditPopupCtrl.pas      # Edit popup control
│   ├── TaskbarIntf.pas        # Windows taskbar interface
│   ├── VirtTreeHandler.pas    # Virtual tree handler
│   ├── Splash.pas/.res        # Splash screen
│   ├── DtmImages.pas/.dfm     # Image data module
│   ├── FrmeBase.pas/.dfm      # Base frame
│   ├── DelphiExtension.inc    # Compiler directives
│   ├── version.inc            # Version include
│   │
│   ├── CodeQualityAnalyzer/   # Code Quality Analyser
│   │   ├── CodeQualityAnalyzer.pas
│   │   ├── CodeQualityCore.pas   # RTL-only analysis core (tested)
│   │   ├── FrmCodeQualityAnalyzer.pas/.dfm
│   │   └── FrmeOptionPageCodeQuality.pas/.dfm
│   │
│   ├── CodeStyleChecker/      # Naming convention checker
│   │   ├── CodeStyleChecker.pas
│   │   ├── CodeStyleCore.pas     # RTL-only checks core (tested)
│   │   ├── FrmCodeStyleChecker.pas/.dfm
│   │   ├── FrmTypePrefixEditor.pas/.dfm  # Variable type prefix rule editor
│   │   └── FrmeOptionPageCodeStyle.pas/.dfm
│   │
│   ├── CompileBackup/         # Pre-compile file backup
│   │   ├── CompileBackupStore.pas        # The .cbk files: write, delete, keep a crash's copy (tested)
│   │   └── FrmeOptionPageCompileBackup.pas/.dfm
│   │
│   ├── CompileProgress/       # Compile progress & Build Statistics
│   │   ├── CompileProgress.pas
│   │   ├── BuildStatisticsCore.pas  # RTL-only compile times per unit (tested)
│   │   ├── CompilerClearOtherStates.pas
│   │   ├── NativeProgressForm.pas
│   │   ├── UnitMetrics.pas    # LOC and complexity calculation
│   │   ├── FrmBuildStatistics.pas/.dfm
│   │   ├── FrmSwitchToModuleProject.pas/.dfm
│   │   └── FrmeOptionPageCompilerProgress.pas/.dfm
│   │
│   ├── ComponentSelector/     # Quick component search
│   │   ├── ComponentSelector.pas
│   │   └── FrmeOptionPageComponentSelector.pas/.dfm
│   │
│   ├── DeadCodeDetector/      # Unused code detection
│   │   ├── DeadCodeCore.pas   # RTL-only analysis core (tested)
│   │   ├── DeadCodeDetector.pas
│   │   ├── FrmDeadCodeDetector.pas/.dfm
│   │   └── FrmeOptionPageDeadCode.pas/.dfm
│   │
│   ├── Decirculariser/        # Circular unit reference ranking and dead-entry removal
│   │   ├── DecirculariserCore.pas  # RTL-only analysis core (tested)
│   │   ├── Decirculariser.pas
│   │   ├── IdeUnitSource.pas  # Reads a unit from its editor buffer or disk, never opens a module
│   │   ├── FrmDecirculariser.pas/.dfm
│   │   └── FrmeOptionPageDecirculariser.pas/.dfm
│   │
│   ├── DependencyViewer/      # Unit dependency visualization
│   │   ├── DependencyViewerCore.pas  # RTL-only scanner, cycles and layer rules (tested)
│   │   ├── DependencyViewer.pas
│   │   ├── FrmDependencyViewer.pas/.dfm
│   │   ├── FrmLayerConfig.pas/.dfm    # Layer configuration dialog
│   │   └── FrmeOptionPageDependencyViewer.pas/.dfm
│   │
│   ├── DSUFeatures/           # Extended IDE settings
│   │   ├── DSUFeatures.pas
│   │   ├── CleanupDebuggeeAtoms.pas  # Sweeps the atom table after a debug session
│   │   ├── VclAtomSweep.pas          # The sweep's Windows calls and thread
│   │   ├── VclAtomSweepCore.pas      # RTL-only: which atoms no living program owns (tested)
│   │   ├── DisableAlphaSortClassCompletion.pas
│   │   ├── TopSearchBarSetting.pas   # The IDE's own TopSearchBar registry value (tested)
│   │   └── FrmeOptionPageDSUFeatures.pas/.dfm
│   │
│   ├── Editor/                # Editor enhancements
│   │   ├── CodeEditorEventsHub.pas    # The code-editor notifier Method Separators and Bookmark Guide share
│   │   ├── CodeEditorFanOut.pas       # RTL-only guarded fan-out the notifier calls its clients through (tested)
│   │   ├── CodeInsightHandling.pas
│   │   ├── DocModuleHandler.pas
│   │   ├── FocusEditor.pas
│   │   ├── ReloadFilesCore.pas        # RTL-only: which changed files are asked about, the Diff copy in the file's own encoding (tested)
│   │   └── FrmReloadFiles.pas/.dfm
│   │
│   ├── SettingsTransfer/      # Export Options: every DDevExtensions option to one file and back
│   │   ├── SettingsTransfer.pas          # The feature: export, import, the save block until restart
│   │   ├── SettingsTransferCore.pas      # IDE-free rules: the archive, its checks, per-machine values (tested)
│   │   └── FrmeOptionPageSettingsTransfer.pas/.dfm  # The options page
│   │
│   ├── Hints/                 # Action Hints: hints of action-bound controls from the action itself
│   │   ├── ActionHintsFeature.pas        # The feature: setting, joining the hint event, teardown
│   │   ├── ActionHintsCore.pas           # IDE-free rules: the hint text, the multicaster check (tested)
│   │   ├── ActionHintsViews.pas          # Which hints change, the change, the hint window (tested)
│   │   └── FrmeOptionPageActionHints.pas/.dfm  # The options page
│   │
│   ├── VisualForms/           # Visual Forms: a window with a picture of each form
│   │   ├── VisualFormsFeature.pas        # The feature: dockable form, menu items, project list, captures
│   │   ├── VisualFormsCore.pas           # IDE-free rules: picture cache, filter, search, layout (tested)
│   │   ├── VisualFormsPicture.pas        # Draws, saves and shrinks a form's picture (tested)
│   │   └── VisualFormsViews.pas/.dfm     # The window's frame, built in code (tested)
│   │
│   ├── BookmarkGuide/         # Bookmark Guide: arrows for bookmarks off screen, a preview
│   │   ├── BookmarkGuideFeature.pas      # The feature: settings, the gutter column, hover and go to
│   │   ├── BookmarkGuideCore.pas         # IDE-free rules: bookmarks above and below, go-to line, previews (tested)
│   │   ├── BookmarkGuideViews.pas        # The preview window
│   │   └── FrmeOptionPageBookmarkGuide.pas/.dfm  # The options page
│   │
│   ├── CodeTemplateWizard/    # Code Template Wizard: make or edit an IDE code template
│   │   ├── CodeTemplateWizard.pas        # The feature: gallery item, Edit and Tools menu items, settings
│   │   ├── CodeTemplateCore.pas          # IDE-free rules: XML, checks, target, overwrite decision (tested)
│   │   └── CodeTemplateViews.pas         # The wizard and New Point windows, built in code
│   │
│   ├── Console/               # Console: a shell in a dockable window, Run in Console
│   │   ├── ConsoleFeature.pas            # The feature: settings, dockable form, menu items, Run in Console
│   │   ├── ConsoleCore.pas               # IDE-free: shells, decoder, history, settings, output buffer and updater, the session (tested)
│   │   ├── ConsoleViews.pas/.dfm         # The window's frame, built in code
│   │   └── FrmeOptionPageConsole.pas/.dfm # The options page
│   │
│   ├── DebugVisualizerWizard/ # Debug Visualizer Wizard: generate a debugger visualizer and its package
│   │   ├── DebugVisualizerWizard.pas     # The feature: gallery item, Tools menu item, opening what was written
│   │   ├── DebugVisualizerCore.pas       # IDE-free: templates, checks, generation, the all-or-none write (tested)
│   │   └── DebugVisualizerViews.pas      # The seven-page wizard, built in code
│   │
│   ├── WatchPropertyGroups/   # Watch Property Groups: a dockable window of property values while debugging
│   │   ├── WatchPropertyGroups.pas       # The feature: dockable form, debugger evaluator and notifier, menus, key binding, settings
│   │   ├── WatchPropertyGroupsCore.pas   # IDE-free rules: property lines, expressions, names, stored text, the run (tested)
│   │   └── WatchPropertyGroupsViews.pas/.dfm # The window's frame and the Modify Property Group dialog, built in code
│   │
│   ├── ExternalModMonitor/    # Real-time external file change detection
│   │   ├── ExternalModMonitor.pas
│   │   ├── ExternalModMonitorCore.pas  # RTL-only queue of held changes (tested)
│   │   └── FrmeOptionPageExternalModMonitor.pas/.dfm
│   │
│   ├── ExcelExport/           # Excel export functionality
│   │   └── FrmExcelExport.pas/.dfm
│   │
│   ├── FileActions/           # File Actions: commands on a file, Copy File To, Delete to the Recycle Bin
│   │   ├── FileActions.pas               # The feature: menus, Project Manager notifier, commands
│   │   ├── FileActionsCore.pas           # IDE-free rules: menus, associates, output folders, Copy To (tested)
│   │   ├── FileActionsMenuAction.pas     # The action behind one menu command (tested)
│   │   ├── FileActionsShell.pas          # Windows calls: ShellExecuteEx, Open With, IFileOperation recycle
│   │   └── FrmeOptionPageFileActions.pas/.dfm
│   │
│   ├── FileCleaner/           # Auto-remove unnecessary files
│   │   └── FrmeOptionPageFileCleaner.pas/.dfm
│   │
│   ├── FileSelector/          # File selector dialog
│   │   ├── UseUnitCore.pas    # RTL-only plan of a uses-clause edit, wildcards (tested)
│   │   └── FrmFileSelector.pas/.dfm
│   │
│   ├── FormDesignerHelpers/   # Form designer enhancements
│   │   ├── LabelMarginHelper.pas
│   │   ├── RemoveExplicitProperty.pas
│   │   ├── RemoveTextHeightProperty.pas
│   │   ├── DesignerSizeGuides.pas    # Window Size Guides: the outlines in the form designer
│   │   ├── SizeGuideDialogs.pas      # Their dialogs
│   │   ├── SizeGuideSettings.pas     # IDE-free settings and rules (tested)
│   │   └── FrmeOptionPageFormDesigner.pas/.dfm
│   │
│   ├── FormMouseScroll/       # Mouse wheel scrolls the form designer
│   │   ├── FormMouseScroll.pas   # The feature and its WH_GETMESSAGE hook
│   │   ├── FormWheelScroll.pas   # IDE-free wheel rules (tested)
│   │   └── FrmeOptionPageFormMouseScroll.pas/.dfm
│   │
│   ├── Images/                # Image resources
│   │   ├── DDevExtensionsLogo.bmp/.svg
│   │   ├── Icon24x24.bmp / Icon32x32.bmp
│   │   └── (other icons and images)
│   │
│   ├── Keybindings/           # Enhanced keyboard shortcuts
│   │   └── FrmeOptionPageKeybindings.pas/.dfm
│   │
│   ├── LibraryPathSorter/     # IDE path management
│   │   ├── LibraryPathSorter.pas
│   │   ├── LibraryPathBackups.pas  # Shared backup history, LibraryPathBackups<ver>.v2.xml (tested)
│   │   ├── LibraryPathRegistry.pas # Reads, writes and sorts the path values (tested)
│   │   ├── PathListMoves.pas       # Moves the selected rows of a list (tested)
│   │   └── FrmLibraryPathSorter.pas/.dfm
│   │
│   ├── MethodSeparators/      # Editor lines above routines
│   │   ├── MethodSeparatorsCore.pas  # RTL-only scan (tested)
│   │   ├── MethodSeparators.pas
│   │   └── FrmeOptionPageMethodSeparators.pas/.dfm
│   │
│   ├── PathCompactor/         # IDE Path Compactor
│   │   ├── PathCompactorCore.pas  # RTL-only compaction logic (tested)
│   │   ├── FolderProbe.pas        # Asks for folders, a dead server once (tested)
│   │   ├── PathCompactorEnvVars.pas
│   │   ├── CreatedVariables.pas   # The record of the variables it created, in the registry (tested)
│   │   ├── PathCompactor.pas
│   │   └── FrmPathCompactor.pas/.dfm
│   │
│   ├── ParallelBuild/         # Parallel Build All
│   │   ├── ParallelBuildCore.pas    # RTL-only plan, schedule, command lines, output parsing (tested)
│   │   ├── ParallelBuildRunner.pas  # Process capture, co-ordinator thread, MSBuild + ecc32 action (tested)
│   │   ├── ParallelBuild.pas        # Build All hook, progress window, Messages view
│   │   └── FrmeOptionPageParallelBuild.pas/.dfm
│   │
│   ├── ProjectGroupSorter/    # Sort Projects in Group
│   │   ├── ProjectGroupSorterCore.pas  # RTL-only .groupproj sort (tested)
│   │   └── ProjectGroupSorter.pas
│   │
│   ├── ProjectSettings/       # Set Versioninfo dialog (the settings manager was removed in 3.24.16)
│   │   └── FrmProjectSettingsSetVersioninfo.pas/.dfm
│   │
│   ├── StartParameterManager/ # Start parameter management
│   │   ├── StartParameterClasses.pas
│   │   ├── StartParameterCtrl.pas
│   │   ├── StartParameterManagerReg.pas
│   │   └── StartParameterRun64.pas
│   │
│   ├── SmartDesktop/          # Desktops chosen by the number of monitors
│   │   ├── SmartDesktop.pas              # The feature and its start-up write
│   │   ├── SmartDesktopCore.pas          # IDE-free rules and the Session write (tested)
│   │   └── FrmeOptionPageSmartDesktop.pas/.dfm
│   │
│   ├── StructureView/         # Structure View collapse ( shortcut and auto-collapse )
│   │   ├── StructureViewCollapse.pas     # The feature, its key binding, notifier and timers
│   │   ├── StructureViewCollapseCore.pas # IDE-free rules (tested)
│   │   └── FrmeOptionPageStructureView.pas/.dfm
│   │
│   ├── TodoAggregator/        # TODO/FIXME comment scanner
│   │   ├── TodoAggregatorCore.pas  # RTL-only tag recognition (tested)
│   │   ├── TodoAggregator.pas
│   │   ├── FrmTodoAggregator.pas/.dfm
│   │   └── FrmeOptionPageTodoAggregator.pas/.dfm
│   │
│   ├── UnitSelector/          # Find Unit / Use Unit dialog
│   │   ├── IDEMenuHandler.pas     # The Find Unit-File menu item
│   │   └── FrmeOptionPageUnitSelector.pas/.dfm
│   │
│   ├── UnreachableCodeDetector/  # Unreachable code detection
│   │   ├── UnreachableCodeCore.pas  # RTL-only scanner (tested)
│   │   ├── UnreachableCodeDetector.pas
│   │   ├── FrmUnreachableCodeDetector.pas/.dfm
│   │   └── FrmeOptionPageUnreachableCode.pas/.dfm
│   │
│   ├── UsesClauseManager/     # Smart uses clause optimization
│   │   ├── UsesClauseManagerCore.pas  # RTL-only analysis core (tested)
│   │   ├── UsesClauseManager.pas
│   │   ├── FrmUsesClauseManager.pas/.dfm
│   │   └── FrmeOptionPageUsesClause.pas/.dfm
│   │
│   ├── EmptyEventHandlerDetector/  # Empty event handler detection
│   │   ├── EmptyEventHandlerCore.pas  # RTL-only analysis core (tested)
│   │   ├── EmptyEventHandlerDetector.pas
│   │   ├── FrmEmptyEventHandlerDetector.pas/.dfm
│   │   └── FrmeOptionPageEmptyHandler.pas/.dfm
│   │
│   ├── DfmLinkGuard/          # Warns when a save drops a link to another module
│   │   ├── DfmLinkGuardCore.pas  # RTL-only decision (tested)
│   │   ├── DfmLinkGuard.pas
│   │   └── FrmeOptionPageDfmLinkGuard.pas/.dfm
│   │
│   ├── DfmPasConsistency/     # DFM/PAS consistency checking
│   │   ├── DfmPasConsistencyCore.pas  # RTL-only comparison (tested)
│   │   ├── DfmPasConsistency.pas
│   │   ├── FrmDfmPasConsistency.pas/.dfm
│   │   └── FrmeOptionPageDfmPas.pas/.dfm
│   │
│   ├── UnusedUnitDetector/    # Unused unit detection
│   │   ├── UnusedUnitCore.pas # RTL-only analysis core (tested)
│   │   ├── UnusedUnitDetector.pas
│   │   ├── FrmUnusedUnitDetector.pas/.dfm
│   │   └── FrmeOptionPageUnusedUnitDetector.pas/.dfm
│   │
│   └── Shared/                # Utilities shared with the tests and tools ( the root Shared\ until 2026-12-13 )
│       ├── AtomicFileReplace.pas      # Replaces a file in one step (tested)
│       ├── ChildProcessJob.pas        # Starts a child process in a job that ends with the IDE (tested)
│       ├── IndexedLifetime.pas        # An IDE registration kept by index, removed once (tested)
│       ├── IntervalTimer.pas          # A timer that stops when its last reference goes (tested)
│       ├── TeardownSteps.pas          # Run every shutdown step, re-raise the first failure (tested)
│       ├── CsvFormat.pas              # CSV and clipboard row rules of every export of a list (tested)
│       ├── ScannedLines.pas           # Where a line of a scanned unit is after an edit (tested)
│       ├── ResultRows.pas             # Sorting and finding the rows of a virtual result list (tested)
│       ├── FileWatcher.pas            # ReadDirectoryChangesW wrapper for file monitoring (tested)
│       ├── ModulePin.pas              # Keeps the DLL loaded when a hook or a worker must be left behind
│       ├── Hooking.pas                # Code hooks (tested)
│       ├── IconData.pas               # Reads an .ico file (tested)
│       ├── ImportHooking.pas
│       ├── ShortCutUses.pas           # Which feature uses which shortcut, for the clash warning (tested)
│       ├── TextDecoding.pas           # A file's bytes into text, an editor's text into a file (tested)
│       ├── FaultRules.pas             # Which exceptions are a fault of ours (tested)
│       ├── VariantDefaults.pas        # A variant as a number, yes/no or text, with a default (tested)
│       ├── TypedNumber.pas            # The number typed in an options box, or the setting as it was (tested)
│       │
│       ├── IDE/                       # IDE utilities
│       │   ├── DirMacros.pas          # $(Name) expansion, IDE-free (tested)
│       │   ├── FrmBase.pas/.dfm
│       │   ├── FrmScanResults.pas/.dfm # Base of the six analysis windows (tested)
│       │   ├── HtHint.pas
│       │   ├── IDEHashLists.pas       # String hash and bucket lists (Pascal, Win64-safe; tested)
│       │   ├── IDEHooks.pas
│       │   ├── IdeDockableWindow.pas  # Base of a window of ours that docks in the IDE
│       │   ├── InheritedFormCreator.pas # Asks the IDE for a form inherited from one of a project
│       │   ├── ThemedDialogs.pas      # Themed message box and centring for dialogs built in code
│       │   ├── IDENotifiers.pas
│       │   ├── IDEDialogs.pas         # IDE theme and message box for dialogs built in code
│       │   ├── IDEModules.pas         # Open modules: modified or not, found by file, reloaded
│       │   ├── GalleryItem.pas    # The File > New > Other item the two wizards share
│       │   ├── IDEUtils.pas
│       │   ├── IdeFolders.pas         # The IDE's projects, user, common and catalogue folders (tested)
│       │   ├── ModuleData.pas
│       │   ├── ProjectResource.pas
│       │   ├── PaletteIconGuard.pas     # Stops the 64-bit IDE's palette icon search at close, before it meets an unloaded package
│       │   ├── ToolsMenuGuard.pas       # Keeps LMD DialogPack's Tools menu item from being freed by the IDE
│       │   ├── ToolsAPIHelpers.pas
│       │   ├── UnitVersionInfo.pas
│       │   ├── VersionInfoKeys.pas    # VerInfo_Keys split and join (tested)
│       │   └── Options/
│       │       ├── TreePages.pas            # The options-page contract: ITreePageComponent, TTreePage
│       │       ├── TreePageOptionsSlot.pas  # Loads and saves one page in the IDE's Options dialog (tested)
│       │       ├── DDevExtOptionsPages.pas  # Adds every page under Third Party > DDevExtensions
│       │       ├── OptionsListHelp.pas      # F1 in the dialog's list of pages opens the guide (tested)
│       │       └── OptionsPageGroups.pas    # Which group each page sits in; an unnamed page is refused (tested)
│       │
│       ├── PascalParser/              # Pascal lexer/parser
│       │   ├── DelphiDesignerParser.pas
│       │   ├── DelphiExpr.pas
│       │   ├── DelphiLexer.pas
│       │   ├── DelphiParserContainers.pas
│       │   ├── DelphiPreproc.pas
│       │   ├── ConditionalTokens.pas  # The tokens under each combination of conditions (tested)
│       │   ├── DirectiveRules.pas     # One reading of include and {$IF} directives (tested)
│       │   ├── ProjectSources.pas     # A project's units from editor buffers or disk, for the detectors
│       │   ├── gllDelphiDFMParser.pas # Lossless DFM parser (tested; used by the DFM Link Guard and Tools/DfmNoiseMeasure)
│       │   └── gllDfmCompare.pas      # Compares two DFM texts component by component (tested; same users)
│       │
│       └── Xml/                       # XML utilities
│           ├── SimpleXmlDoc.pas
│           ├── SimpleXmlImport.pas
│           └── SimpleXmlIntf.pas
│
├── CompileInterceptor/            # Compiler interceptor library
│   ├── Bin/                       # Build output
│   │   ├── CompileInterceptorW.dll
│   │   └── CompileInterceptorWx64.dll
│   ├── lib/                       # Compiled DCU files
│   └── Source/
│       ├── CompileInterceptorW.dpr/.dproj
│       ├── CompileInterceptor.inc
│       ├── CompilerHooks.pas
│       ├── FileStreams.pas
│       ├── InterceptDispatch.pas  # Interceptor registry and dispatch (tested)
│       ├── InterceptImpl.pas
│       ├── InterceptIntf.pas
│       └── InterceptLoader.pas
│
├── DDevExtUnitTests/              # The DUnitX test suite, with its own README.md
│
└── Tools/                         # Additional tools
    ├── CheckIdeImports/           # Check-IdeImports.py, run by hand after every RAD Studio update: does each Bin DLL's IDE package import still exist?  Set-OlderIdeImports.ps1, run by every build: lets the DLLs load into an older Delphi 13
    ├── DfmNoiseMeasure/           # Console tool, run by hand: measures the IDE noise in saved .dfm files and checks the links between modules (Check-DfmLinks.ps1; Help.md)
    ├── LinkMapFile/
    └── MenuIcons/                 # make_icons.py: draws the Tools menu icons and compiles Source/MenuIcons.res
        └── ReadMe.md
```

### Key Files

| File | Purpose |
|------|---------|
| `Source/Main.pas` | Registers all plugins with the IDE, and shuts them down as named steps |
| `Source/PluginConfig.pas` | Base class for plugin settings |
| `Source/SettingsDocument.pas` | The settings file every feature shares (XML storage) |
| `Source/RegisterPlugins.pas` | Plugin registration logic |
| `Source/Shared/PascalParser/DelphiLexer.pas` | Tokenizes Pascal source code |
| `Source/Shared/PascalParser/DelphiDesignerParser.pas` | Reads a module's uses, requires and contains clauses |
| `Source/CompileProgress/UnitMetrics.pas` | Calculates LOC and cyclomatic complexity |
| `Source/Shared/IDE/ToolsAPIHelpers.pas` | Tools API helper functions |
| `Source/Shared/IDE/IDEDialogs.pas` | IDE theming for dialogs built in code, and a themed message box |
| `Source/Shared/IDE/KeyFaultGuard.pas` | Keeps an exception in a shortcut's handler out of the IDE's key handling |
| `Source/Shared/IDE/IDEModules.pas` | Open modules: modified or not, found by file, reloaded |
| `Source/Shared/IDE/Options/DDevExtOptionsPages.pas` | Puts each feature's options page in the IDE's Options dialog |
| `Source/Shared/IDE/Options/OptionsPageGroups.pas` | The table of options page groups: add a new page here |

### Adding a New Feature

1. Create a new folder under `Source/`
2. Create the plugin unit (use existing plugins as templates)
3. Create form/options page if needed
4. Register in `RegisterPlugins.pas` via `RegisterLateLoader` with the feature's name, inside its `DisabledPlugins.IsDisabled` check for the same name.  A key binding's handler runs through `KeyFaults.Run` ( `KeyFaultGuard.pas` )
5. Add the feature's name to `AllFeatureNames` in `FeatureSwitches.pas`
6. Give its options page a group in `cPageGroups` in `Source/Shared/IDE/Options/OptionsPageGroups.pas`: a page the table does not name is refused
7. Add the units to `D_D130/DDevExtensions.dpr` and `.dproj`
8. Describe it in `Users Guide.md`, `Help.md`, this file and `CHANGELOG.md`


## Menu Structure

All DDevExtensions tools are organized under a single submenu in the Tools menu, in five groups ( 4.8.4; Debugger 4.10.4; Shell 4.12.5 ):

```
Tools
  └── DDevExtensions
        ├── Code Analysis
        │     ├── Code Quality Analyser...
        │     ├── Unused Unit Detector...
        │     ├── Dead Code Detector...
        │     ├── Unreachable Code Detector...
        │     ├── Empty Event Handler Detector...
        │     ├── DFM/PAS Consistency...
        │     ├── Code Style Checker...
        │     └── TODO/FIXME Aggregator...
        ├── Units
        │     ├── Dependency Viewer...
        │     ├── Uses Clause Manager...
        │     ├── Decirculariser...
        │     └── Visual Forms       ( also View > Visual Forms )
        ├── Files
        │     ├── File Actions        ( submenu, new in 4.7.4 )
        │     └── New Code Template...  ( new in 4.9.4; at the end of the group, as it loads after File Actions )
        ├── Debugger
        │     ├── Watch Property Groups  ( new in 4.10.4; also View > Debug Windows, after Watches )
        │     └── New Debug Visualizer...  ( new in 4.11.5; also File > New > Other )
        ├── Shell
        │     ├── Console  ( new in 4.12.5; also View > Tool Windows )
        │     └── Run in Console  ( new in 4.12.5; also Run, after Run Without Debugging )
        ├── ─────────────
        ├── Options...
        ├── User Guide
        ├── Copy Diagnostic Report  ( new in 4.1.1 )
        └── About...
  ├── IDE Path Sorter...       (new in 3.9.0 - moved from DDevExtensions submenu)
  ├── Sort Projects in Group...  (directly below IDE Path Sorter)
  ├── IDE Path Compactor...
  └── Build Statistics...      (at the end of the Tools menu, when enabled)
```

The groups always come in this order, whatever order the tools load in, and a group with no tool left ( switched off, or in `DisabledFeatures` ) is not shown; within a group the order is the order `RegisterPlugins.pas` registers the tools.  Help.md "DDevExtensions Menu Structure" gives the detail.

![The Tools menu with DDevExtensions and its Code Analysis submenu open](Help/Images/ddevextensions-menu.png)

This keeps all DDevExtensions functionality in one convenient location, with the IDE Path Sorter positioned as a general IDE tool in the main Tools menu.

## Features

### Editor

**Bookmark Guide** (default: on, new in 4.13.5)
A gutter column of its own shows an arrow on the editor's top row when a bookmark lies above the lines on screen, and on the bottom row when one lies below.  Rest the mouse on an arrow to see those bookmarks' code, each with the routine it is in; click one to go to it.  Where the column sits, how much code a preview shows, where a bookmark gone to is put and the hover delay are on its options page.  `DisabledFeatures` name: `BookmarkGuide`.

**Disable Source Formatter hotkey** (default: off)
Prevents the IDE's source formatter from being triggered accidentally. Useful if you prefer manual formatting or use a different formatting tool.

**Editor tab double click action** (default: zoom)
Configures what happens when you double-click an editor tab. Options include zooming the editor to full screen or super-zoom mode for distraction-free coding.

**Parallel Build All** (default: on) - **New in 3.25.16**
Makes the IDE's Build All Projects, and Build All on the group's right-click menu in the Project Manager, build a project group's projects several at a time (eight by default), each in its own MSBuild process.  A progress window lists each project's state and time and stays open at the end.  Packages go first and in dependency order; a failed project stops only its dependents.  Runs EurekaLog (`ecc32`) on a Release build of a project with a `.eof`.  Switch it off in Options > DDevExtensions > Build > Parallel Build All to get the IDE's own build.  Proven in the Delphi 13 IDE, 64-bit and 32-bit.

**Method Separators** (default: on) - **New in 3.23.15**
Draws a faint line above each top-level routine, class / record / interface declaration and `initialization` / `finalization` section, so long units are easier to scan.  Documentation comments directly above a routine stay below its line.  Line style, a custom colour and the kinds of block separated are set in Options > DDevExtensions > Editor > Method Separators.  Idea from [Tulip Method Separators](https://github.com/SamerAssil/Tulip_Method_Separators) by Samer Assil.

**Structure View Collapse** (default: on, no shortcut; new in 4.4.3)
Collapses the Structure View with a shortcut of your choice, set on the Key Bindings page, and, when you ask for it, by itself on each switch to the code editor.  From XE Plus Pack by Jeremy North, through Plus Pack.

**Enhanced Key Bindings** (default: on)
Provides additional keyboard shortcuts and improved cursor navigation:
- Tab key indents selected lines
- Extended Home key behavior (toggle between start of text and start of line)
- Improved Ctrl+Left/Right word navigation
- Ctrl+Alt+Shift+Up/Down to move lines or blocks of code ( the keys can be changed )
- Ctrl+Alt+PgUp to find the declaration of the identifier under the caret
- **New in 3.4.1** - Toggle between the interface and implementation sections ( off until you switch it on and choose its keys )

**Replace Open File At Cursor** (default: off)
Replaces the default "Open File At Cursor" behavior with an enhanced version that provides better file resolution and search capabilities.

### Form Designer

**Set TLabel.Margins.Bottom to zero** (default: on)
Automatically sets the bottom margin of TLabel components to zero when created in the form designer. Prevents unwanted spacing issues in form layouts.

**New in 3.26.18 - DFM Link Guard** (default: on)
Compares a form's `.dfm` before and after every save and warns, on the "DFM Link Guard" tab of the Messages pane, when the save removed a link to another module's component ( `DataSource = dmMain.dsCustomers` ) that the module no longer has ( renamed or removed outside the designer: Delphi 13 drops that link without a word ), or that still exists while its module is not open.  A link the user removes while its module is open and has the component, or that moved elsewhere, is not reported.  Warns only; it never changes a file.

**Remove Explicit\* properties** (default: off)
Prevents ExplicitLeft, ExplicitTop, ExplicitWidth, and ExplicitHeight properties from being saved to DFM files. Reduces form file clutter and avoids merge conflicts in version control.

**New in 3.2 - Remove TextHeight property** (default: off)
Prevents the TextHeight property from being saved to DFM files. Eliminates font-rendering related phantom changes across different machines.

**Window Size Guides** (default: on) - **New in 3.27**
Draws dotted outlines of standard window sizes ( VGA, SVGA, XGA, WXGA and others you choose ) around the form being designed, with the form's own size below it.  Sizes, colours and line style are on the Form Designer options page.  Idea from XE Plus Pack's Resolution Selector by Jeremy North.

**Form Mouse Scroll** (default: on) - **New in 4.3.3**
Lets the mouse wheel scroll the form designer, which Delphi 13 does not do by itself.

### Component Palette

**Component Selector** (default: off, no hotkey)
Adds a toolbar with a search box to the IDE.  Type part of a component's name and pick it from the list that drops down, then click on the form to place it.  The toolbar is hidden until you switch the feature on; a hotkey can be set.

### Compiler/Build

**Auto-save editor files after successful compile** (default: off)
Automatically saves all modified editor files once, after a build in which every project compiled. Ensures your source files are always saved when the build succeeds.  Runs in the 32-bit and 64-bit IDE ( the 64-bit IDE since 2026-12-13 ), the only option on the Compilation page that does; Compile Backup, on a page of its own, runs in both too.

**Switch project to current file's project** (default: on)
When compiling a file that belongs to a different project than the active one, prompts you to switch to that project first. Prevents accidentally compiling with wrong project settings.  32-bit IDE only.  Its option is on the Projects page since 4.6.4.

**Compile Progress improvements**
Adds a progress bar to the compile dialog and shows compilation progress in the Windows taskbar. Provides visual feedback during long compilations.

**Release compiler unit cache before compiling** (default: off)
Clears the compiler's internal unit cache before each build. Can help resolve rare caching issues at the cost of slightly longer compile times. A "High" option releases even more aggressively.

**File Cleaner** (default: on)
Automatically removes unnecessary files after saving, such as .ddp files and empty Model/History folders. Keeps your project directories clean.  The .ddp files go to the Recycle Bin since 4.4.14.  Removing empty Model folders defaults to off since 3.24.16, as an empty Model folder is usually deliberate.

**Compile Backup** (default: on)
Before each compile, writes every modified editor buffer and form to `<file>.cbk` beside it, so unsaved work survives an IDE crash during the compile.  A backup left by a crash is never overwritten or deleted.  Saving the file deletes its backup, and so does closing it ( Delete backup after close, on by default ).  The IDE's own Editor files autosave ( Tools > Options > IDE > Saving ) saves every buffer on compile, which leaves nothing to back up: Compile Backup is useful only with that option off.  Runs in the 32-bit and 64-bit IDE ( the 64-bit IDE since 2026-12-13 ).

**New in 3.0 - Build Time Statistics** (default: on)
Tracks how long each unit takes to compile and displays the results in a sortable list. Helps identify slow-compiling units and optimize build times. Features include:
- Per-unit compile time tracking in milliseconds
- **New in 3.1** - Lines of Code (LOC) per unit
- **New in 3.1** - Cyclomatic Complexity per unit (measures code complexity based on decision points)
- Sortable columns (unit name, duration, LOC, complexity, file path)
- Summary statistics: total units, total LOC, average complexity
- Double-click to open unit in editor
- Export to CSV for further analysis
- Copy selected entries to clipboard
- **New in 3.7.0** - Style Issues tab: Shows all Code Style Checker violations from the last compile when "Run style check after compile" is enabled
- **New in 3.7.0** - Style Issues features: sortable columns, double-click navigation, export to CSV, copy to clipboard
Access via Tools → "Build Statistics..." when enabled. Can also auto-show after each build.  It works in both IDEs ( the 64-bit IDE since 2026-12-22 ); on the Compilation options page only the two Release compiler unit cache options are disabled on the 64-bit IDE, with a hint.

### Project Manager

**Show project for active file in Project Manager** (default: on)
Adds the owning project's name, in brackets, to the file selected in Project Manager, so a unit shared by several projects shows which one it was opened through.  32-bit IDE only.  Its option is on the Projects page since 4.6.4.

**Activate Project** (default: on, new in 4.6.4)
Project > Activate Project: a list of the group's projects to make one active, an Alt+Tab-style Switch Project popup ( Ctrl+Alt+Shift+D, backwards Ctrl+Alt+Shift+B; both editable on the Key Bindings page ) with a picture per project ( `SwitchProject.png`/`.jpg`/`.bmp` beside the project, else its executable's icon ), and Create Preview from Clipboard.  From XE Plus Pack by Jeremy North, through Plus Pack.

**Code Template Wizard** (default: on, new in 4.9.4)
A wizard that makes or edits an IDE code template: File > New > Other > Code Template Wizard, Edit > Edit Code Template ( enabled when the active file is an `.xml`; save it first ) or Tools > DDevExtensions > Files > New Code Template.  Four pages: Details ( name, author, description, invoke, surround, in place, file name and folder ), Code ( seven languages, the delimiter, the code, its points, a New Point dialog ), Scripts ( the Delphi script functions on the template's enter, leave, validate and exit events and on each point ) and Summary ( the XML, Open in Editor, Install and Finish to `Documents\Embarcadero\Studio\code_templates\<Language>`, Finish to the folder ).  It never writes over a different file without asking, and asks before dropping parts of an edited file it cannot keep.  It remembers the author and folder last used.

**File Actions** (default: on, new in 4.7.4)
A File Actions submenu on the Project Manager's right-click menu ( files, projects, folders ), on the editor tab's right-click menu, as a top-level menu after Component and under Tools > DDevExtensions: Copy Filename, Copy File Path, Copy File To ( a folder picker, a unit's form file with it, never overwriting unasked, then an offer to open the copy ), Command Line Here, Open Containing Folder, Open With, Open in Notepad, Delete File ( with its associates and the `.dcu` of every platform and configuration, to the Recycle Bin only ), Read Only, Execute and Execute as Admin.  From XE Plus Pack by Jeremy North, through Plus Pack.

**Sort Projects in Group** (default: on) - **New in 3.21.9**
Tools > Sort Projects in Group... puts the projects of the open project group in alphabetical order.  The group is saved, backed up, sorted and reopened.

**Set Project Versioninfo dialog**
Provides a dialog to set version information across multiple projects in a project group simultaneously. Useful for coordinating version numbers across related projects.  Each version part accepts 0 to 65535, and the final values, resets and increments included, are checked before anything is written.  Each Apply writes only its own field, to every build configuration ( every platform, or the active one ) whose value differs; the others keep their own values.  Increment adds to each configuration's own numbers, so a Release build number goes up from Release's value, not the active configuration's.  It also sets the main icon of the projects, for every configuration and platform.

**Project Start Parameters** (default: on, its toolbar hidden until you show it)
Allows you to define and manage multiple sets of command-line parameters for running your application. Quickly switch between different debug configurations.

### IDE

**Action Hints** (default: on, new in 4.14.6)
Toolbar buttons and other controls bound to an IDE action show a hint of their own: the command in bold with its shortcut, the action's longer description below it, and a note when the command is unavailable.  It joins the IDE's hint event only when that event is shared through `TApplicationEvents`, and otherwise leaves it and says so in the Messages view.  Switch it off on its options page.  `DisabledFeatures` name: `ActionHints`.  Idea from XE Plus Pack's Hints by Jeremy North.

**Export Options** (default: on, new in 4.15.6)
Exports every DDevExtensions option to one zip file and imports one, on its options page: for another machine, or to go back.  An import keeps a backup of the settings it replaces and takes effect when Delphi restarts; it is refused while another Delphi IDE runs.  The Path Compactor's per-machine record never travels.  `DisabledFeatures` name: `SettingsTransfer`.  Idea from XE Plus Pack's Export Options by Jeremy North.

**Smart Desktop** (default: on, nothing chosen) - **New in 4.5.4**
Chooses which saved desktops Delphi opens with, by the number of monitors, for a computer that is sometimes docked.

**Search Bar at the Top** (default: off) - **New in 3.28**
Puts the code editor's search bar at the top of the editor, through the IDE's own undocumented setting.  It is on the Extended IDE Settings page and takes effect when Delphi restarts.

**Delete Global Atoms of Killed Programs** (default: on) - **New in 4.18.11**
A Delphi program that is killed leaves entries in Windows' global atom table; when the table is full, the clipboard and the administrator prompt stop working until you log off.  This removes them in the background and keeps whatever a running program may still need.  It is on the Extended IDE Settings page.

**Find Unit/Use Unit replacement dialog** (default: on)
Replaces the standard Find Unit and Use Unit dialogs with an enhanced version with search, filtering by column and folder, and adding several units at once.

**Improved reload changed files dialog**
Enhances the dialog that appears when external file changes are detected. Provides better information and more control over how changed files are handled: files with unsaved changes start unticked, and reloading one asks first.  32-bit IDE only.

**New in 3.12.4 - External Mod Monitor** (default: on)
Monitors project directories in real-time for externally modified files and silently refreshes them in the IDE. Unlike the standard IDE behaviour (which only detects changes on focus), this feature uses the Windows `ReadDirectoryChangesW` API to detect changes immediately. Features include:

- Real-time directory monitoring with no external dependencies
- Silent auto-refresh via `IOTAModule.Refresh` — no dialog interruption
- 200ms debounce to prevent reload storms during batch operations (e.g., git checkout)
- Holds changes while Delphi compiles and loads them when the compile ends
- Never overwrites files with unsaved editor changes
- Configurable monitored extensions (default: `.pas`, `.inc`, `.dfm`, `.dpr`, `.dproj`, `.dpk`)
- Configurable debounce interval
- Reference-counted directory watches (shared across multiple open projects)
- Can be disabled via Options if Embarcadero fixes the IDE's own detection
- **New in 3.13.4** - Windows balloon notification showing which files were refreshed (configurable)
- **Changed in 3.24.16** - Watches the folder of every unit (each folder once, however many projects share it), not only the project folder; re-syncs with the open projects every 5 seconds; ignores the IDE's own saves; checks every module editor, not only source editors, before refreshing.  The 64-bit IDE behaves the same since 2026-12-13.

Configure via Options > DDevExtensions > Files > External Mod Monitor.

**Show all inheritable modules** (default: off)
Shows all available forms and data modules in the inheritance dialog, not just those from the current project. Useful when inheriting from forms in packages.

**New in 3.0 - Dependency Viewer** (default: on)
Shows a visual tree of unit dependencies within your project. Helps developers understand code structure and identify potential issues. Features include:

- Tree view of all project units with their dependencies
- Separate display of interface and implementation uses clauses
- **New in 3.3.0** - "Uses" / "Used By" view modes - toggle between forward dependencies and reverse dependencies ("what units use this unit?")
- **New in 3.3.0** - Dependency depth indicator - shows how deep each unit sits in the dependency chain (e.g., `[0]` = no project dependencies, `[3]` = depends on units at depth 2)
- Circular reference detection with visual indicators
- **New in 3.3.0** - Units in any circular reference marked with `(!)` prefix in the tree (e.g., `(!) [1] ReportsFrm`)
- **New in 3.3.0** - Enhanced circular reference display showing which uses clause causes each link (`-[I]->` for interface, `-[impl]->` for implementation)
- **New in 3.3.0** - Color-coded circular reference count (green=none, orange=10-99, red=100+)
- **New in 3.3.0** - Click a circular reference to highlight its members in the tree in bold red
- **New in 3.3.0** - Double-click a circular reference to open the first unit in the editor
- **New in 3.3.0** - Auto-sizing tree panel based on longest unit name
- **New in 3.5** - Conditional compilation support - reads project defines and evaluates `{$IFDEF}`, `{$IFNDEF}`, `{$IF Defined(...)}` blocks to exclude inactive code from analysis, eliminating false positive circular references
- **New in 3.3.0** - Impact Analysis panel - select any unit to see:
  - Direct dependents count (units that directly use the selected unit)
  - Transitive dependents count (all units affected, including indirect dependencies)
  - Risk level indicator (Safe/Low/Medium/High) with color-coded visual
- **New in 3.6.0** - Export Circular References: Export all detected circular references to CSV or TXT files for external analysis. CSV format includes unit chains with uses clause types; TXT format provides human-readable reports with detailed chain descriptions.
- **New in 3.6.0** - Layer Violation Detection: Define architectural layers (UI, Business, DataAccess, Core) using unit name patterns with wildcards (* and ?). Configure allowed dependencies between layers in a visual matrix. Detect and report violations where units depend on layers they shouldn't access. Features include:
  - Configurable layers via "Layers..." button
  - Pattern-based unit assignment (e.g., `*Frm` matches all form units)
  - Visual dependency matrix with checkbox rules
  - "Check Layers" analyzes project against rules
  - Color-coded violation count (green=none, orange=10-49, red=50+)
  - Double-click violation to navigate to source unit
  - Export violations to CSV or TXT
  - Default configuration for typical Delphi architecture included
- Double-click tree nodes to open unit in editor
- Expand/collapse for navigation

Access via Tools → DDevExtensions → Units → "Dependency Viewer..." when enabled.

**Visual Forms** (default: on, new in 4.0.0 Beta)
Shows the project's forms, frames and data modules as small pictures in a dockable window; click your way to a form by its look.  From Plus Pack by Jeremy North.

Access via View → Visual Forms, Ctrl+Shift+F12, or Tools → DDevExtensions → Units → "Visual Forms".

**Decirculariser** (default: on)
Finds the groups of units that depend on each other, puts those one careless edit away from a "Circular unit reference" error first, and says what it would take to break each link.  It can remove `uses` entries that nothing needs, after asking.

Access via Tools → DDevExtensions → Units → "Decirculariser..." when enabled.

**New in 3.6.0 - Code Quality Analyser** (default: on)
Lists commented-out code, empty and catch-all exception handlers, objects created without try/finally and, when switched on, magic numbers and hardcoded strings.  Each check and its settings are on its options page.

Access via Tools → DDevExtensions → Code Analysis → "Code Quality Analyser..." when enabled.

**New in 3.0 - Unused Unit Detector** (default: on)
Scans your project for units in uses clauses that aren't actually referenced in code. Helps reduce compile times and clean up unnecessary dependencies. Features include:

- Detects unused units in both interface and implementation sections
- **Rewritten in 3.24.16 to err on "used"** (before that it never reported anything): only units whose source it can find are judged; never a unit with initialization/finalization (or a `begin..end.` block), a class constructor/destructor, `Register`, a class/record helper, an operator, an interface-section include or a linked `{$R}`/`{$L}` file, nor an entry inside `{$IF*}`; a unit is reported only when none of its declarations appears in the code or the form
- Cannot detect a unit needed only so that an inline routine can expand (removing it gives hint H2443); the results and the options page say so
- Shows source file, unused unit name, section, and line number
- Double-click to navigate directly to the uses clause
- Right-click → "Add to Ignore List" to exclude false positives (e.g., component registration units)
- Ignore list also configurable via DDevExtensions Options
- Export results to CSV or copy to clipboard
Access via Tools → DDevExtensions → Code Analysis → "Unused Unit Detector..." when enabled.

**New in 3.1 - TODO/FIXME Aggregator** (default: on)
Scans your project for TODO, FIXME, HACK, BUG, NOTE, and other comment markers and displays them in a centralized list. Features include:

- Detects common patterns: TODO, FIXME, HACK, BUG, NOTE, XXX; several in one comment are each listed
- Parses optional priority: TODO(high):, FIXME(low):
- Filter by category and priority
- Sortable columns (unit, category, priority, line, text)
- Double-click to navigate to source line
- Export to CSV or copy to clipboard
- Configurable patterns via DDevExtensions Options
Access via Tools → DDevExtensions → Code Analysis → "TODO/FIXME Aggregator..." when enabled.

**New in 3.1 - Code Style Checker** (default: on)
Checks your code for Delphi naming convention compliance and common anti-patterns. Features include:

**Naming Convention Rules:**
- Type names should start with T (e.g., TMyClass); enumerations, sets and generic types too
- Interface names should start with I (e.g., IMyInterface)
- Field names should start with F (e.g., FMyField)
- Exception types should start with E (e.g., EMyError)
- Pointer types should start with P (e.g., PMyRecord)
- Parameter names should start with A (optional, off by default)
- **New in 3.6.0** - Variable Type Prefix Rules: Additional check for variable names against custom type-to-prefix mappings (e.g., String=s, Integer=i, Boolean=l). Supports `array of X` syntax. Includes conflict detection when rule patterns overlap.
- **New in 3.6.0** - Unit Scope Names: Flags uses clauses missing scope prefixes (e.g., `SysUtils` should be `System.SysUtils`).

**New in 3.7.0 - Anti-Pattern Detection:**
- Empty Finally Blocks: Detects `finally` blocks with no statements
- Nested With Statements: Detects `with` statements nested more than one level deep
- Deep Nesting: Detects control flow nesting exceeding a configurable depth (default: 4 levels)
- Long Methods: Detects methods exceeding a configurable line count (default: 100 lines)
- Long Parameter Lists: Detects methods with too many parameters (default: 6)

**Results Features:**
- Filter by rule type, category (Naming Convention vs Anti-Pattern), and severity
- Double-click to navigate to source
- Export to CSV or copy to clipboard
- Enable/disable individual rules via DDevExtensions Options
Access via Tools → DDevExtensions → Code Analysis → "Code Style Checker..." when enabled.

**New in 3.1 - Dead Code Detector** (default: on)
Detects procedures, functions, and fields that are never referenced in your project. Features include:

- Detects unused procedures and functions, including methods (since 3.24.16)
- Detects unused private and protected fields
- Automatically ignores: virtual/override methods, constructors/destructors, event handlers (those wired only in a form file too), methods that may implement an interface, published members, message handlers and members carrying an attribute (used through RTTI)
- When a project file cannot be read, reports only private and unit-local symbols, which nothing outside the unit can use
- Filter by element type (Procedure, Function, Field) and scope
- Wildcard ignore patterns (e.g., *Click, Get*)
- Double-click to navigate to source
- Right-click → "Add to Ignore List" for false positives
- Export to CSV or copy to clipboard
Access via Tools → DDevExtensions → Code Analysis → "Dead Code Detector..." when enabled.

**New in 3.3.1 - Unreachable Code Detector** (default: on)
Finds code that can never execute because it follows a statement that always exits the current scope. Features include:

- Detects code after Exit, Raise, Break, Continue, Halt, and Abort calls
- Smart detection: ignores conditional terminators (e.g., `if X then Exit;` - the code after is reachable)
- Case statement aware: recognizes terminators inside case branches (e.g., `0: Exit;` followed by `1: ...`)
- Handles variables named after keywords (e.g., `Continue := False;` is recognized as an assignment)
- Properly skips string literals including Delphi 12+ triple-quoted multi-line strings
- Conditional compilation aware: reads the active configuration's project defines plus the compiler's predefined symbols (such as `MSWINDOWS`) and correctly handles `{$IFDEF}`, `{$IFNDEF}`, `{$IF}`, `{$ELSEIF}` and `{$ELSE}` blocks
- Shows the project name being scanned
- Shows the reason why the code is unreachable
- Filter by reason type (After Exit, After Raise, After Break, etc.)
- Double-click to navigate to the unreachable line
- Export to CSV or copy to clipboard

**Known Limitations:**
- An `{$IF}` condition that depends on more than the defines ( a constant, a comparison, `Declared` ) cannot be judged, and the block is skipped
- Assembly blocks with embedded jumps are not analyzed
- Only scans the implementation section (interface section is skipped)

**Note:** This is a static analysis tool and may not catch all cases. Results should always be manually verified before making code changes.

Access via Tools → DDevExtensions → Code Analysis → "Unreachable Code Detector..." when enabled.

**New in 3.4 - Uses Clause Manager** (default: on)
Automatically analyzes which symbols from each unit are used in the interface vs implementation sections, then recommends moving units to their optimal uses clause location. Features include:

- Build exports database from project search paths (shows unit count when complete)
- Analyze current unit's identifier usage in interface and implementation sections
- Recommend optimal uses clause placement for each unit
- Show which identifiers from each unit are used and where
- Apply changes with full undo support (Ctrl+Z)
- **Since 3.24.16, edits entry by entry**: moves are planned against the editor's current text, re-analysed before applying, and written as one undoable edit of the clause bytes only, so `{$IFDEF}` blocks, comments and `in '...'` paths survive; a clause shape it cannot edit safely is refused with the reason
- **Right-click "Move to Recommended Section"** to move selected unit(s) individually
- A unit moves only when the move cannot change what a name means; otherwise the Reason column says what stands in the way
- Export results to CSV or copy to clipboard
- Double-click to navigate to source

**How it works:**
1. Click "Build Database" to scan all units in the project's search path and build an exports database
2. Click "Analyse Unit" to analyse the current file's identifier usage
3. Review the recommendations showing which units should move between uses clauses
4. Click "Apply Changes" to automatically reorganize the uses clauses

**Decision Logic:**
- A unit should be in the **interface** uses clause if ANY of its identifiers appear in the interface section
- A unit should be in the **implementation** uses clause if ALL of its identifiers appear only in the implementation section
- A unit the database does not know ( the Delphi library's own, for instance ), or one whose move could make a name come from another unit, stays where it is

**Known Limitations:**
- Only the units on the project's search path are known; the others are never moved
- Implicit uses (System unit) are not analyzed
- Generic type parameters require full analysis
- First database build is slow (subsequent analyses are fast)

Access via Tools → DDevExtensions → Units → "Uses Clause Manager..." when enabled.

**New in 3.8.0 - IDE Path Sorter** (default: on)
Provides a tool to manage and organize Delphi IDE paths with backup/restore capability. Features include:

- **Dual-panel interface**: Left panel shows original paths (read-only), right panel is editable working area
- **All path types supported**: Library Path, Browsing Path, Debug DCU Path, HPP Output Directory, Namespace Prefixes, Package DCP Output, Package DPL Output, Translated Debug Library Path, Translated Library Path, Translated Resource Path
- **All platforms**: Win32, Win64, and any other platforms configured in the IDE
- **New in 3.13.4** - Platform category filter checkboxes (All, Windows, Android, iOS, ARM, macOS, Linux) with persistent state
- **Sort alphabetically**: One-click alphabetical sorting of paths
- **Manual reordering**: Move entries up/down/top/bottom using buttons or drag-and-drop
- **Delete entries**: Right-click any entry and select "Delete Entry" to remove it
- **Duplicate detection**: Duplicate paths highlighted in red bold text for easy identification; the same folder after macros are expanded counts ( 4.18.9, the Path Compactor's rule )
- **Cross-panel highlighting**: Click an entry in working panel to highlight all matching entries in original panel (confirms duplicates existed in original)
- **Automatic backup**: Creates backup before applying changes (configurable)
- **Backup history**: View, restore, or delete previous backups
- **Manual backup**: Create named backups at any time
- **New in 3.9.0** - Path counts displayed in panel labels
- **New in 3.9.0** - Deleted entry counter with mismatch warning
- **New in 3.9.0** - Missing path highlighting (pink background, maroon text)
- **New in 3.9.0** - "Show Missing Paths..." context menu on original panel
- **New in 3.9.0** - Resizable Original Panel via horizontal splitter
- **New in 3.9.0** - Form position, size, and panel width preserved between sessions
- **New in 3.9.1** - Reminder dialog shown when closing after changes applied

**Important Notes:**
- Path order affects unit resolution - the first matching unit found wins
- Always review changes before applying, especially for Library Path
- Backups are stored in `%APPDATA%\DDevExtensions\LibraryPathBackups<DelphiVersion>.v2.xml` (since 3.24.16; the old `LibraryPathBackups<DelphiVersion>.xml` is imported once, read only, and left for older builds), shared with the IDE Path Compactor
- **For the sorted/reworked paths to take effect, you must close and reopen Delphi**

Access via Tools → "IDE Path Sorter..." (below Build Tools...) when enabled.

**IDE Path Compactor** (default: on) - **New in 3.22.11**
Shortens the IDE's library paths by putting variables in place of folders that many entries share, and can remove duplicate, missing and dead entries ( each off until you tick it, and listed before anything is written ).  Every changed value is backed up into the IDE Path Sorter's history.

Access via Tools → "IDE Path Compactor..." when enabled.

**New in 3.4.1 - Empty Event Handler Detector** (default: on)
Finds event handlers that have empty bodies (just begin/end with no code). These are typically leftover from double-clicking components in the form designer. Features include:

- Detects common event handler patterns (OnClick, OnChange, OnCreate, etc.)
- Shows class name, method name, and line number
- Double-click to navigate to source
- **Non-modal dialog**: Stays open while you work in the IDE; clears results when closed
- Export to CSV or copy to clipboard

Access via Tools → DDevExtensions → Code Analysis → "Empty Event Handler Detector..." when enabled.

**New in 3.4.1 - DFM/PAS Consistency Checker** (default: on)
Detects inconsistencies between DFM files and their corresponding PAS file field declarations. Catches bugs that can occur after renaming or refactoring. Features include:

- **Missing in PAS**: Component exists in DFM but field is not declared in the form class
- **Missing in DFM**: Field declared in PAS but no corresponding component in DFM (orphaned declaration)
- **Type Mismatch**: Component exists in both but types differ (e.g., TButton in DFM, TLabel in PAS)
- Shows PAS Type/Line and DFM Type/Line for precise navigation (line columns centered)
- **Filter by control type**: Focus on Input Controls (TEdit, TComboBox, TButton - likely need attention) or Passive Controls (TLabel, TPanel - usually safe to ignore)
- Double-click navigation: Opens form designer and selects the component (Missing in PAS) or navigates to PAS declaration (Missing in DFM, Type Mismatch)
- **Non-modal dialog**: Stays open while you work in the IDE; clears results when closed
- Export to CSV or copy to clipboard

**Note:** "Missing in DFM" intelligently filters out:
- Non-component types (TStringList, TList, TBitmap, TThread, etc.)
- Method parameters (correctly skips procedure/function parameter declarations)
- State/activity types (TGridDrawState, TCloseAction, etc.)
- Abstract base classes used as variables (TDataSet, TComponent, TControl)

Not all "Missing in PAS" findings indicate problems - passive controls (TLabel, TPanel) often don't need declarations as they're purely visual.

Access via Tools → DDevExtensions → Code Analysis → "DFM/PAS Consistency..." when enabled.

### Debugger

**Console** (default: on, new in 4.12.5)
cmd, Windows PowerShell or pwsh in a dockable window ( View > Tool Windows > Console ), and Run > Run in Console, which makes the active project and runs it in that window with the chosen Start Parameters, or its Run Parameters when none is chosen.  The shell, the font and the colours are on its options page.

**Debug Visualizer Wizard** (default: on, new in 4.11.5)
A wizard that generates a debugger visualizer for Delphi 13: a value replacer, an external viewer ( with an optional viewer frame, docked and themed ) or both, and a design-only package to install it.  File > New > Other > Debug Visualizer, or Tools > DDevExtensions > Debugger > New Debug Visualizer.  The files are written all or none; with Open in the IDE the package joins the project group.  Close a generated visualizer's viewers before uninstalling its package.

**Watch Property Groups** (default: on, new in 4.10.4)
A dockable window that shows the values of a named group of properties ( Left, Top, Width, Height, ... ) of one object while debugging: type the object ( or select it in the editor before opening the window; blank is `Self` ), choose a group and Show.  The values are evaluated in the window's own list, not added as IDE watches, and again at each pause after the process ran; a getter that stops at a breakpoint halts that until Refresh.  New, Edit and Delete manage the groups ( the Modify Property Group dialog checks the name and remembers its size ).  View > Debug Windows > Watch Property Groups ( after Watches ) or Tools > DDevExtensions > Debugger; no default shortcut ( XE Plus Pack's Ctrl+Shift+W is CnPack's Create a Snapshot ), one can be set on the Key Bindings page.  The window is saved in the IDE desktop.  `DisabledFeatures` name: `WatchPropertyGroups`.

**Don't break when starting spawned processes** (default: off)
Prevents the debugger from breaking into newly spawned child processes. Useful when debugging applications that launch other executables.

**Show confirmation dialog for Ctrl+F1 while debugging** (default: on)
Shows a confirmation prompt before opening context-sensitive help (Ctrl+F1) during a debug session. Prevents accidentally interrupting debugging to view help.

---

*The version is in `Source/version.inc` and both `.dproj` files; what changed in each is in `CHANGELOG.md`.*
