"""Check that every IDE package symbol a DDevExtensions DLL imports is exported by the installed IDE.

Why: the Win32 DLL binds its coreide / delphicoreide imports statically ( `delayed` there breaks the
hooks, see CHANGELOG 3.16.4 ), and the compiler never checks an `external ... name` against the BPL.
If a RAD Studio update renames or removes one of those symbols, Windows refuses to load the whole DLL
into the 32-bit IDE.  Run this after every RAD Studio update, patch or repair, and after adding an
import.

  python -I Tools\\CheckIdeImports\\Check-IdeImports.py [dll ...]

With no arguments it checks both DLLs in Bin.  Exit code 0 when every static
import resolves, 1 when one does not ( the DLL will not load ), 2 on a usage or file error.  A missing
DELAYED import is a warning only: that feature fails when it is first used.  Neither DLL has had one from an IDE package since 4.1.6.

The names are read from the import tables here, not taken from pefile, which leaves out a name with a `%` in
it ( every generic interface parameter has one ) without a word.

A name a DLL looks up by itself ( GetProcAddress ) is no import.  Those are found as text in the DLL and
looked for in every package of the IDE; a missing one is a warning too: that feature stays off.

It also fails when a DLL needs the start-up routine of a designide unit that Delphi 13.0 is not known to have: that
DLL loads here and not in an older Delphi 13 ( issue 1 of the public repository ).  Set-OlderIdeImports.ps1 takes such
a unit out after the link; add the new one there.

Needs the pefile package ( pip install pefile ).
"""
import glob
import os
import re
import sys

try:
    import pefile
except ImportError:
    print('Check-IdeImports: the pefile package is missing ( pip install pefile ).')
    sys.exit(2)

STUDIO = r'C:\Program Files (x86)\Embarcadero\Studio\37.0'
HERE = os.path.dirname(os.path.abspath(__file__))
BIN = os.path.normpath(os.path.join(HERE, '..', '..', 'Bin'))
DEFAULT_DLLS = [os.path.join(BIN, 'DDevExtensionsD130.dll'), os.path.join(BIN, 'DDevExtensionsD130x64.dll')]

# pefile stops reading a module's exports after 8,192 names by default ( its max_symbol_exports
# argument ); rtl370.bpl and the IDE packages export far more, which would report most imports as
# missing.  The default is bound when pefile loads, so it must be passed to every PE().
MAX_EXPORTS = 1000000
# The longest symbol name read; the longest one in use has a few hundred characters
MAX_NAME = 4096

# The units of designide370.bpl whose start-up routine the packages of Delphi 13.0 ( build 57242 ) import, so 13.0 has them
UNITS_OF_13_0 = set("""
    actioneditors basedock baseideframe bccstrs brandingapi brccstrs clangstrs classstructureviewapi
    codequeryapi codetemplateapi colnedit commonoptionstrs componentdesigner cppcommonstrs cppsym dccstrs
    debugapi deploymentapi designconst designeditors designer designertypes designinterfaces designintf
    designmenus designwindows deskform deskstrs deskutil dlgform dmform dockform docktoolform dsnconst
    editintf editortabstypes editorviewapi editorviewsupport embeddeddesignerform embeddedformdesigner events
    expertfilter exptintf filehistoryapi fileintf firecov formread frmprint idecreators idecustomframe
    idedockpanel idedocktabset idehelp ideimageresources idemenuaction idemessages identityapi idetheme.utils
    ilinkstrs internalapi.gallery internalapi.getit internalapi.recentfiles istreams joindock libconst libhelp
    linkredr lspinsightapi metasupport paletteapi passym percentagedocktree personalityconst
    personalityfiletraitsapi picedit pipeutil platformapi platformconst processutil propertycategories
    propinspapi proxies stfilsys stredit stringsedit structureviewapi surface symbols tabdock tasmstrs
    templspadjust tlibstrs toolintf toolsapi toolsapi.ai toolsapi.editor toolsapi.ui toolsapi.welcomepage
    toolutils toolwnds toplevels treeintf update valueedit vcleditors vclsprigs viewselector virtintf
    waitdialog wctlform wizardapi
""".split())

_export_cache = {}


def bpl_folder(pe):
    """The IDE folder whose packages a DLL of this bitness loads."""
    is64 = pe.FILE_HEADER.Machine == pefile.MACHINE_TYPE['IMAGE_FILE_MACHINE_AMD64']
    return os.path.join(STUDIO, 'bin64' if is64 else 'bin')


def exports_of(path):
    """The set of names a module exports, cached."""
    if path not in _export_cache:
        pe = pefile.PE(path, fast_load=True, max_symbol_exports=MAX_EXPORTS)
        pe.parse_data_directories(directories=[pefile.DIRECTORY_ENTRY['IMAGE_DIRECTORY_ENTRY_EXPORT']])
        names = set()
        if hasattr(pe, 'DIRECTORY_ENTRY_EXPORT'):
            for sym in pe.DIRECTORY_ENTRY_EXPORT.symbols:
                if sym.name:
                    names.add(sym.name.decode('latin-1'))
        _export_cache[path] = names
    return _export_cache[path]


def import_names(pe, entry, delayed):
    """The names one package is asked for, read from the import table itself; imports by ordinal have none."""
    size = 8 if pe.OPTIONAL_HEADER.Magic == pefile.OPTIONAL_HEADER_MAGIC_PE_PLUS else 4
    table = entry.struct.pINT if delayed else entry.struct.OriginalFirstThunk or entry.struct.FirstThunk
    names = []
    while True:
        value = int.from_bytes(pe.get_data(table, size), 'little')
        if value == 0:
            break
        if not value >> (size * 8 - 1):
            names.append(pe.get_string_at_rva(value + 2, MAX_NAME).decode('latin-1'))
        table += size
    lost = {imp.name.decode('latin-1') for imp in entry.imports if imp.name} - set(names)
    if lost:
        raise ValueError('the import table of %s was read wrongly: %s' % (entry.dll.decode('latin-1'), sorted(lost)[0]))
    return names


def package_imports(pe):
    """Each ( kind, package, names ) a DLL imports; Windows DLLs are not ours to check."""
    for attr, kind in (('DIRECTORY_ENTRY_IMPORT', 'static'), ('DIRECTORY_ENTRY_DELAY_IMPORT', 'delayed')):
        for entry in getattr(pe, attr, []):
            module = entry.dll.decode('latin-1')
            if module.lower().endswith('.bpl'):
                yield kind, module, import_names(pe, entry, kind == 'delayed')


def check(dll):
    """Return ( missing static, missing delayed, checked ) for one DLL."""
    pe = pefile.PE(dll)
    folder = bpl_folder(pe)
    missing_static, missing_delayed, checked = [], [], 0
    for kind, module, names in package_imports(pe):
        target = missing_static if kind == 'static' else missing_delayed
        bpl = os.path.join(folder, module)
        if not os.path.isfile(bpl):
            target.append('%s ( package not found in %s )' % (module, folder))
            continue
        checked += len(names)
        target.extend('%s!%s' % (module, name) for name in names if name not in exports_of(bpl))
    return missing_static, missing_delayed, checked


def started_unit(name):
    """The unit, in lower case, whose start-up or shut-down routine a mangled name is; None for any other name."""
    match = re.fullmatch(r'@(.+)@(?:initialization|Finalization)[$]qqrv', name)
    if match:
        return match.group(1).replace('@', '.').lower()
    match = re.fullmatch(r'_ZN(.+)(?:14initialization|12Finalization)Ev', name)
    if not match:
        return None
    rest, parts = match.group(1), []
    while rest:
        digits = re.match('[0-9]+', rest).group()
        end = len(digits) + int(digits)
        parts.append(rest[len(digits):end])
        rest = rest[end:]
    return '.'.join(parts).lower()


def newer_units(dll):
    """The designide units a DLL starts that Delphi 13.0 is not known to have."""
    units = {started_unit(name) for _, module, names in package_imports(pefile.PE(dll))
             if module.lower() == 'designide370.bpl' for name in names}
    return sorted(units - UNITS_OF_13_0 - {None})


def counted_texts(data, start, whole):
    """The texts beginning with start that have their length in the two bytes before them, as an attribute's text has:
    nothing marks the end of one, so it is found by its length only.  One that runs on to a zero as a longer name is no
    such text: the last letter and the zero of the literal before it were taken for a length."""
    texts = set()
    for match in re.finditer(b'(?=' + start + b')', data):
        at = match.start()
        size = int.from_bytes(data[at - 2:at], 'little') if at >= 2 else 0
        if 4 < size <= 1024 and re.fullmatch(whole, data[at:at + size]):
            literal = re.match(whole + rb'(?=\0)', data[at:at + 1100])
            if literal and literal.end() > size:
                continue
            texts.add(data[at:at + size])
    return texts


def check_looked_up(dll):
    """Return ( missing, checked ) for the mangled names a DLL holds as text but does not import."""
    pe = pefile.PE(dll)
    imported = {name for _, _, names in package_imports(pe) for name in names}
    with open(dll, 'rb') as f:
        data = f.read()
    if pe.OPTIONAL_HEADER.Magic == pefile.OPTIONAL_HEADER_MAGIC_PE_PLUS:
        found = set(re.findall(rb'(?<![A-Za-z0-9_])_ZN[A-Za-z0-9_]+(?=\0)', data))
        found.update(m.replace(b'\0', b'') for m in re.findall(rb'_\0Z\0N\0(?:[A-Za-z0-9_]\0)+', data))
    else:
        # '@Unit@Name...'.  The byte before one can be anything: an attribute's text has its length there
        # Each text is read whole, or the end of an imported '@$xp$...@Classes@TList' would count as a name
        texts = set(re.findall(rb'@[!-~]+(?=\0)', data))
        texts.update(m.replace(b'\0', b'') for m in re.findall(rb'(?:@\0)(?:[!-~]\0)+', data))
        found = {n for n in texts if re.fullmatch(rb'@[A-Z][A-Za-z0-9_]*@[A-Za-z0-9_@$%]+', n)}
        found |= counted_texts(data, rb'@[A-Z][A-Za-z0-9_]*@', rb'@[A-Z][A-Za-z0-9_]*@[A-Za-z0-9_@$%]+')
    found |= counted_texts(data, rb'_ZN', rb'_ZN[A-Za-z0-9_]+')
    names = {n.decode('ascii') for n in found} - imported
    missing = set(names)
    # The packages most likely to have them first; the rest only for what is still missing
    packages = glob.glob(os.path.join(bpl_folder(pe), '*.bpl'))
    for bpl in sorted(packages, key=lambda p: ('coreide' not in p.lower() and 'debugide' not in p.lower(), p.lower())):
        if not missing:
            break
        missing -= exports_of(bpl)
    return sorted(missing), len(names)


def main(argv):
    dlls = argv or DEFAULT_DLLS
    failed = False
    for dll in dlls:
        if not os.path.isfile(dll):
            print('Check-IdeImports: no such file: %s' % dll)
            return 2
        missing_static, missing_delayed, checked = check(dll)
        if checked == 0 and not missing_static:
            print('Check-IdeImports: %s imports nothing from a package: is it the right file?' % dll)
            return 2
        print('%s: %d package imports checked, %d static missing, %d delayed missing'
              % (os.path.basename(dll), checked, len(missing_static), len(missing_delayed)))
        for name in missing_static:
            print('  FAIL static  %s' % name)
        for name in missing_delayed:
            print('  WARN delayed %s' % name)
        newer = newer_units(dll)
        for name in newer:
            print('  FAIL start-up of %s: an older Delphi 13 may not have this unit' % name)
        failed = failed or bool(missing_static or newer)
        missing, looked_up = check_looked_up(dll)
        print('  %d names looked up at run time, %d missing' % (looked_up, len(missing)))
        for name in missing:
            print('  WARN looked up %s' % name)
    print('RESULT: %s' % ('FAIL - a DLL above will not load into its IDE, or not into an older one' if failed else 'PASS'))
    return 1 if failed else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
