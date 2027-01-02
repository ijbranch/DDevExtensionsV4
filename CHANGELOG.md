# Changelog

What changed in DDevExtensions 4, for the people who use it.

A version is numbered major.feature.fix: the second number goes up when a feature is added, changed or removed, the third when something is repaired.  The third does not go back to 0 when the second goes up, and releases can skip numbers.

The betas had higher numbers than the release 4.0.0, which holds everything in them: a version marked `-beta` below is older.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [4.1.6] - 2027-01-02

### Fixed
- (2027-01-02) Move Line/Block could tear folded code apart.  A fold in the way is now opened first, and the next press moves.  Breakpoints stay with their lines; they used to be deleted.  And with Persistent Blocks on, the block moves only while the caret is on it.
- (2027-01-02) DFM Link Guard missed a link lost in an inherited form, and one lost while its component was moved to another parent.
- (2027-01-02) DFM/PAS Consistency did not report a dataset field of the wrong type, or one left in the class.
- (2027-01-02) Start Parameters: the first choice reformatted a hand-written `.params` file.  Only the choice, and the line that names your `.params.local` file, change now.
- (2027-01-02) Start Parameters: the warning about a faulty file disappeared while the fault was still there; and `exists( 'name' )` is now looked for beside the file it is written in.
- (2027-01-02) Two IDEs running at once could overwrite each other's watch property group without asking.
- (2027-01-02) IDEs started with a profile of their own ( `bds.exe -rName` ) shared the library path backups and the list of created variables with the normal one.
- (2027-01-02) A control character pasted into a backup's description could make the whole backup history unreadable.
- (2027-01-02) Uses Clause Manager could advise a move that made a circular unit reference, and cut off the word "implementation" in its list.
- (2027-01-02) Debug Visualizer Wizard: very long texts gave a unit that did not compile.
- (2027-01-02) Code Quality Analyser: a thread set to free itself, and an exception that is raised, were reported as missing a try/finally.
- (2027-01-02) The Console did not notice `exit` while a program left behind kept writing.
- (2027-01-02) Many smaller faults: windows that said nothing when they could not do what was asked, and two false reports of the analysers.

### Changed
- (2027-01-02) Release Compiler Unit Cache covers the Windows platforms only.

## [4.1.5] - 2027-01-01

### Fixed
- (2027-01-01) File Actions in the editor's right-click menu showed and ran the wrong command, depending on the line the cursor was in, or raised an error.  This was added to 4.1.5 a few hours after it was first published: if you downloaded it before, please download it again.  The file version of the first one is 4.1.5.25.
- (2027-01-01) Code Quality Analyser: an object held by an interface was reported as missing a try/finally when the variable was declared without a type and took it from a parameter or another variable ( `var Test := ATest;` ).
- (2027-01-01) Code Quality Analyser: an object assigned to a parameter of a nested routine was reported when a variable of the routine around it had the same name.

## [4.1.4] - 2026-12-31

### Fixed
- (2026-12-31) Code Quality Analyser: creating a record declared inside a class ( `TClass.TItem.Create` ) was still reported as missing a try/finally when another class had the same short name.
- (2026-12-31) Code Quality Analyser: a component created with an owner was reported when the owner was not called `Self`, `Owner`, `AOwner` or `Application`, or when more parameters followed it.

## [4.1.3] - 2026-12-31

### Fixed
- (2026-12-31) Code Quality Analyser: creating a record that a library declares was still reported as missing a try/finally, and so was an object held by an interface whose name does not start with `I` and a capital letter.  The library's source must be on the search path, the library path or the browsing path.

## [4.1.2] - 2026-12-30

### Added
- (2026-12-29) Tools > DDevExtensions > Copy Diagnostic Report puts the facts a problem report needs on the clipboard, without file paths, your user name or the computer's name.  Nothing is sent.

### Fixed
- (2026-12-30) Code Quality Analyser: creating a record that your project declares was reported as missing a try/finally.
- (2026-12-30) Reload Changed Files kept coming back for a changed project group, and asked even with Delphi's option to ask switched off ( 32-bit IDE ).
- (2026-12-30) Release Compiler Unit Cache also releases the other platforms of the project you compile ( 32-bit IDE ).
- (2026-12-29) DDevExtensions did not load into a Delphi 13 older than 13.2: Windows said "Entry Point Not Found" and named `IDEEditorControlBridge`.

## [4.0.0] - 2026-12-27

The first formal release of version 4, and the first with its source.  If you have a beta, install this over it: the number is lower,
but it is newer, and your settings are kept.  Below is what changed since the last beta, 4.5.17.

### Added
- (2026-12-27) The complete source, under the Mozilla Public License 2.0, with its tests.
- (2026-12-27) The user guide has a table of the names that switch each feature off when Delphi does not start properly, and says where to report a fault.
- (2026-12-27) Parallel Build All can leave projects out of the EurekaLog step, and says why when Delphi has to build the group itself.
- (2026-12-27) Dependency Viewer: open a unit from the tree with a right-click or Enter.  Build Statistics: Enter opens the selected file.
- (2026-12-27) External Mod Monitor says when a file you have open is deleted or renamed on disk.

### Changed
- (2026-12-27) Saving the settings, the Decirculariser and the IDE Path Compactor are faster, and the Decirculariser can be stopped at any unit.
- (2026-12-27) The code-analysis windows name the files they could not read, say "Showing x of y" while a filter is set, and let you select several results.
- (2026-12-27) The IDE Path Sorter lists the newest backup first, deletes an entry with Del, and scrolls sideways to the end of a long path.
- (2026-12-27) The Code Quality Analyser looks for magic numbers and hard-coded strings only if you switch those checks on: there were so many that they hid the rest.  If you have saved that options page in a beta, your choice is kept.
- (2026-12-27) The Uses Clause Manager shows the units to move in bold.
- (2026-12-27) Ignore patterns of the Dead Code Detector take `*` anywhere, and it reads units found through the project's search path.
- (2026-12-27) File Actions and External Mod Monitor refuse a list of file types with something in it they cannot use, and say what.
- (2026-12-27) The credits are worded the same everywhere: ideas from XE Plus Pack ( Jeremy North, JED Software ) and Plus Pack ( Dave Nottage, Delphi Worlds ), code written by Ian Branch and Claude Code.  Dave gave his permission and asked to be named.

### Removed
- (2026-12-27) The Form Designer option "Do not store the PixelsPerInch property into the DFM".  Delphi 13 leaves the value out at 100% scaling by itself, and at any other scaling the file needs it.

### Fixed
- (2026-12-27) The Uses Clause Manager deleted a `//` comment behind a unit it moved.  The comment moves with its unit now, or the move is refused, and a unit with start-up code of its own is no longer recommended for a move.
- (2026-12-27) Start Parameters: one condition that cannot be read no longer empties the whole list; the toolbar shows "(!)" and the reason.
- (2026-12-27) A minimised window comes back when you choose its menu item again.
- (2026-12-27) The shortcuts of Find Unit and the Component Selector also work in the code editor, and the Component Selector's list stays on the screen.
- (2026-12-27) Tab with Persistent Blocks on could indent a selected block elsewhere in the file.
- (2026-12-27) The IDE Path Compactor and the IDE Path Sorter offered to remove paths with a variable that only a build defines, such as `$(ProductVersion)`.
- (2026-12-27) Replacing a Visual Forms picture could lose the old one when the new one could not be stored, and Enter in its window dropped the new picture instead of keeping it.
- (2026-12-27) Settings that could not be saved as Delphi closed are reported at the next start.
- (2026-12-27) Use Unit names every unit it left out, and Use Unit and Visual Forms see include files you have not saved yet.
- (2026-12-27) Sort Projects in Group says that open files may be closed, and checks that it can finish before it closes the group.
- (2026-12-27) The installer's list is up to date after an uninstall.
- (2026-12-27) Cancelling a parallel build could leave a project file empty or cut short; the file is now put back.
- (2026-12-27) The IDE Path Compactor offered to remove paths on a drive that was unplugged or not connected, and Create Backup in the IDE Path Sorter could save old paths.  Enter now answers No to questions about removing or losing something.
- (2026-12-27) The Unused Unit Detector could list a unit your program needs: one with exported DLL routines, one that only brings in another unit, or one with certain conditional declarations.
- (2026-12-27) The Uses Clause Manager no longer moves a unit for a name that Delphi itself provides, nor when inline routines would stop being expanded.
- (2026-12-27) The Code Template Wizard lists everything it would leave out of a template before saving it.
- (2026-12-27) The Code Quality Analyser reports an empty `on E: Exception do ;`, the Code Style Checker no longer asks for a "T" on another name for an interface, pointer or exception, and the DFM/PAS check copes with small types inside a form's class.
- (2026-12-27) The Dead Code Detector warns when an unused field may be there for a memory layout.
- (2026-12-27) Method separators no longer disappear after a routine with a variable called `Operator`.
- (2026-12-27) A damaged Visual Forms picture could stop Delphi for good.
- (2026-12-27) A review of every feature, button and menu item found about a hundred faults; all of the following came from it.
- (2026-12-27) Set Versioninfo could change another project than the one whose values were shown.
- (2026-12-27) The IDE Path Compactor could replace a variable such as `$(BDS)` by a fixed folder.
- (2026-12-27) The Unused Unit Detector, Dead Code Detector, Unreachable Code Detector, Empty Event Handler Detector and Decirculariser listed code or units that are needed.
- (2026-12-27) Saving the settings in one IDE could undo what the other had saved, and a message could say they were saved when they were not.
- (2026-12-27) The Code Quality Analyser reported a missing try/finally for objects that need none, and the Dead Code Detector listed routines a linked object file needs.
- (2026-12-27) The DFM/PAS Consistency Checker took many edit boxes and grids of other makers for passive controls.
- (2026-12-27) The installer did not say to extract the zip first when it was started from inside it.
- (2026-12-27) An option that this Delphi does not allow stayed ticked without a word; it is named in Messages now.
- (2026-12-27) A plain letter could become a shortcut for the whole IDE.
- (2026-12-27) Delphi could crash or wait for ever as it closed, when another plug-in had changed the same Delphi function or a watched folder did not answer.
- (2026-12-27) Parallel Build All shows the message of a build event that failed; a cancelled build names a file that has no EurekaLog, and resource compiler errors are shown.
- (2026-12-27) Start Parameters: one bad included file no longer loses the sets after it, and a set written over several lines runs as one line.
- (2026-12-27) Console: PowerShell 7 from the Microsoft Store is found, `cls` works at every prompt, and progress output can be read.
- (2026-12-27) Open File At Cursor opened the wrong one of two files with the same name, and missed some search paths.
- (2026-12-27) Console: the toolbar buttons can be clicked anywhere on their captions; only the top of them worked.
- (2026-12-27) Bookmark Guide: resting the mouse on an arrow did not open the preview.
- (2026-12-27) Bookmark Guide: the lower arrow was missing while code above the last row on screen was folded.

## [4.5.17-beta] - 2026-12-24

### Added
- (2026-12-24) Three features that worked only in the 32-bit Delphi now work in the 64-bit one too: the Use Unit / Find Unit window, the parameters you choose in the Start Parameters toolbar, and Show All Inheritable Modules, which adds the frames of the other projects in the group to the Tool Palette's Frames list. Also fixed: an error that could appear as 64-bit Delphi closed while the Welcome page was loading its news.

## [4.4.17-beta] - 2026-12-24

### Changed
- (2026-12-24) The credits name Dave Nottage ( Delphi Worlds ) for Plus Pack and Jeremy North ( JED Software ) for XE Plus Pack.
- (2026-12-24) The Debug Visualizer Wizard writes new source code for the visualizers it makes, and the Code Template Wizard's messages say what to do.
- (2026-12-24) Window Size Guides start with a new list of 17 desktop sizes, up to 3840 x 2160, and new colours.  A list you have already saved stays as it is.

### Fixed
- (2026-12-24) Visual Forms: Inherit from this Form could add the new form to another project when a different project became active at that moment.

## [4.4.16-beta] - 2026-12-24

### Changed
- (2026-12-24) The timer and the dockable window base under Console, Visual Forms, Watch Property Groups and the Structure View collapse are written anew.  Nothing should look or work differently; tell us if one of those windows does.

## [4.4.15-beta] - 2026-12-24

### Fixed
- (2026-12-24) Many smaller faults found in a full review are fixed.  Among them: Parallel Build All no longer builds two projects together that write their compiled units into the same folders, and waits when Windows is short of threads; Use Unit and the Uses Clause Manager keep comments and unit scope names right; the Decirculariser no longer offers to remove an entry that a form still needs; Run in Console refuses a path that the Command Prompt would change; the IDE no longer waits for a library folder on a server that is switched off.

## [4.4.14-beta] - 2026-12-24

### Fixed
- (2026-12-24) Ten smaller faults: the Path Compactor keeps the variables a failed undo still needs, and Remove Unused names files it could not read; Use Unit keeps a moved unit's path; Execute as Admin refuses a batch file whose path has more than one percent sign; importing settings stops before changing anything when the backup history is damaged; File Cleaner sends .ddp files to the Recycle Bin; the installer reports a refused uninstall and keeps the old file when a copy fails; Set Versioninfo says when an increment changed nothing; Add to Ignore List takes every selected row; the Code Template Wizard explains settings it cannot save.

## [4.4.13-beta] - 2026-12-24

### Fixed
- (2026-12-24) Watch Property Groups reads its values again when you change one in Evaluate/Modify, and when you make another paused program current.  In the 32-bit IDE, the first run after you repair a broken .params file uses your stored choice again.

## [4.4.12-beta] - 2026-12-24

### Fixed
- (2026-12-24) When a feature cannot start, a message names it and all the others start as usual.  An error behind a shortcut is shown once and can no longer block the keyboard.  In the 32-bit IDE, DDevExtensions no longer switches off another plug-in that extends the same Delphi function.

## [4.4.11-beta] - 2026-12-24

### Fixed
- (2026-12-24) The Empty Event Handler Detector no longer lists handlers that must stay, and finds more of those that can go.  Double-clicking a result of a code check opens the right line after you have edited the unit.  External Mod Monitor accepts file types without the dot.  The Code Quality Analyser no longer reports interface variables, the Code Style Checker finds long methods that contain an anonymous method, and the Dependency Viewer and the DFM/PAS Consistency Checker no longer show a misleading result during or after a stopped scan.

## [4.4.10-beta] - 2026-12-24

### Fixed
- (2026-12-24) A file with a very long path ( 219 to 259 characters ) could not be saved by the features that write files.
- (2026-12-24) Code Template Wizard: saving an edited template under a new name dropped comments and unknown settings without a word.  They are listed first now, and nothing is saved until you say Yes.
- (2026-12-24) Parallel Build All could run EurekaLog on an exe from an earlier build and report the project as done.  It now reports such a project as failed.

## [4.4.9-beta] - 2026-12-24

### Fixed
- (2026-12-24) File Actions: Read Only on a project's source file no longer throws away Project Options you have not saved yet.
- (2026-12-24) Set Versioninfo: applying or increasing a version no longer gives the Debug and Release settings their own copies of version details they share.  Copies made by an earlier version stay until you remove them in Project Options.
- (2026-12-24) IDE Path Compactor: Apply no longer refuses with "close the Options dialog" when it is only a unit with "Options" in its name that is open.

## [4.4.8-beta] - 2026-12-24

### Fixed
- (2026-12-24) Unused Unit Detector: a unit needed only for the values of an unnamed enumeration is no longer reported as unused.
- (2026-12-24) IDE Path Sorter: a backup you create yourself is marked "(kept)" and stays until you delete it.  Backups you made with an earlier version can still be replaced by newer automatic ones.
- (2026-12-24) Compile Backup: when the disk is full, the last good copy is kept instead of being replaced by an incomplete one.
- (2026-12-24) Set Versioninfo: a text with a semicolon is refused with a message, because Delphi would cut it off there.  Before, it damaged the version details.
- (2026-12-24) Start Parameters: a personal settings file that holds only your comments is no longer deleted.
- (2026-12-24) Start Parameters: choosing an entry no longer empties an entry or macro that is incomplete, such as one with no name.  It is kept as you typed it.

## [4.4.7-beta] - 2026-12-23

### Changed
- (2026-12-23) User Guide: the picture of the DDevExtensions menu is up to date and shows User Guide.
- (2026-12-23) User Guide: the troubleshooting section explains the access violation that Delphi itself could show when the 64-bit IDE closed.

### Fixed
- (2026-12-23) 64-bit IDE: closing it while the Tool Palette icons were still loading could sometimes end in an access violation.  This is a fault in the IDE itself; DDevExtensions now works around it.

## [4.4.6-beta] - 2026-12-23

### Fixed
- (2026-12-23) Installer: when one of the two IDEs cannot be offered, it now says which one and why.
- (2026-12-23) User Guide: the order of the two Home key presses, and where the section toggle lands, are now described correctly.
- (2026-12-23) Keys: Esc cancels or closes the Parallel Build All window, Enter no longer closes the Dependency Viewer, and buttons no longer share a shortcut letter.
- (2026-12-23) IDE Path Sorter: a network computer that does not answer no longer delays the list once for every path on it.  IDE Path Compactor: it no longer asks to apply when nothing is left to do.
- (2026-12-23) Code Style Checker: three wrong unit-name suggestions corrected.
- (2026-12-23) Visual Forms: a full disk can no longer replace a good picture with a damaged one.
- (2026-12-23) Find Unit / Use Unit: resource scripts and text files are no longer written into the uses clause.
- (2026-12-23) Console: Run in Console names a working directory that does not exist, instead of using another folder.
- (2026-12-23) Options: when settings cannot be saved until the IDE is restarted, for example after an import, you are now told.
- (2026-12-23) Set Versioninfo: a number that cannot be used is refused, not replaced by another one, and you are told when there was nothing to change.
- (2026-12-23) Closing a Code Analysis, Decirculariser or Dependency Viewer window during a scan now stops the scan and closes the window; the close used to be ignored.

## [4.4.4-beta] - 2026-12-23

### Fixed
- (2026-12-23) Dependency Viewer: an apostrophe in a multi-line string no longer hides the uses clauses after it.  Code Quality Analyser: a text with "..." in it is no longer taken for a file path.
- (2026-12-23) Decirculariser: it tells you how many files it could not read.  Dead Code Detector: it reads the include files of the project file, and says that code only another project uses is listed too.
- (2026-12-23) DFM/PAS Consistency Checker: no more false "Missing in PAS" rows for a form class written once for each {$IFDEF} branch.
- (2026-12-23) Watch Property Groups: when you edit the group on show, its values follow at once.
- (2026-12-23) Visual Forms: the one-row and fixed layouts have a sideways scroll bar and keep their place, and right-clicking a form in the designer no longer loads other forms.
- (2026-12-23) Console: the Command Prompt works when you have set a prompt of your own in Windows; Run in Console said it was busy every time.
- (2026-12-23) Code Style Checker: changing a filter or the sort order no longer freezes the IDE when there are thousands of results.  It also checks names it used to skip, and no longer reports constants and parameters as types or fields.

## [4.4.3-beta] - 2026-12-23

### Fixed
- (2026-12-23) F1 did nothing in the list on the left of the Options dialog.  On one of our pages it now opens that page's section of the user guide, and on DDevExtensions or one of its groups the section about changing settings.

## [4.3.3-beta] - 2026-12-23

### Added
- (2026-12-23) The zip now holds this changelog and the third-party notices.  The front page lists the known limits, and a form helps you report a problem.
- (2026-12-23) Press F1 in a DDevExtensions window or options page to open the user guide at the section about it.

### Removed
- (2026-12-23) The option Disable Package Cache: Delphi 13 starts without that cache unless its own registry setting says otherwise.

## [4.1.3-beta] - 2026-12-23

### Added
- (2026-12-23) Tools > DDevExtensions > User Guide opens this guide from the IDE.  The installer puts it beside the plug-in and unblocks it, so its pages are no longer empty.

## [4.0.3-beta] - 2026-12-23

### Changed
- (2026-12-23) The user guide is now in the zip with the plug-in.  Unblock the zip in its Properties before you extract it, and the guide opens normally.
- (2026-12-23) The user guide is now offered as the Windows help file only; its pages and pictures are no longer in this repository.

### Fixed
- (2026-12-23) Disable Source Formatter hotkey and Disable Package Cache now work in Delphi 13, where they did nothing.  The guide now says that the PixelsPerInch option covers data modules only: forms keep theirs, because they are scaled from it.

## [4.0.2-beta] - 2026-12-23

### Fixed
- (2026-12-23) Please update: a full check of the plug-in found and fixed several faults.  Console: Enter runs what you typed, not an older command that starts the same way.  Dead Code Detector: it no longer lists the methods an interface declares, which must not be deleted.  Unused Unit Detector and Decirculariser: a unit that includes a file in its implementation is kept.  Tab: in the 64-bit IDE it expands code templates again.  Set Versioninfo: the new numbers show after Execute.  External Mod Monitor: it waits while a dialog is open.  Also put right: Find Unit and Use Unit, IDE Path Compactor, Export Options, Watch Property Groups, File Actions and the installer.

## [4.0.1-beta] - 2026-12-23

### Fixed
- (2026-12-23) The start-up screen and the About box show which build is running, such as 4.0.1.0 Beta.  Before, every build said 4.0.0.0.
- (2026-12-23) The installer is the 32-bit one again, which finds installed IDEs more reliably.

## [4.0.0-beta] - 2026-12-23

The first public beta of version 4, for the 32-bit and the 64-bit IDE of Delphi 13.  These are the main changes since version 3.

### Added
- (2026-12-23) After ideas from XE Plus Pack ( Jeremy North ) and Plus Pack ( Dave Nottage ): Activate Project, File Actions, Smart Desktop, Visual Forms, Console, Code Template Wizard, Watch Property Groups, Bookmark Guide, Action Hints, Debug Visualizer Wizard, Form Mouse Scroll, Export Options and Structure View collapse.
- (2026-12-23) Build Statistics works in the 64-bit IDE.
- (2026-12-23) The Tools menu items have icons.
- (2026-12-23) A user guide, to read here or as a Windows help file.

### Changed
- (2026-12-23) All options are in the IDE's own Tools > Options, under Third Party > DDevExtensions.

### Removed
- (2026-12-23) Support for Delphi 12 and older: stay with version 3 there.

## Older versions

Version 3 and its changes: https://github.com/ijbranch/DDevExtensionsV3/blob/main/CHANGELOG.md
