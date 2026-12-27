"""Build "Help\\User Guide.chm" from "Users Guide.md".

Run it after every edit of the guide:   python Help\\genhelp.py
Needs pandoc on the PATH and Microsoft HTML Help Workshop (hhc.exe).
A test can name another guide and output:   python Help\\genhelp.py <guide.md> <out.chm>

Pictures: put them in Help\\Images\\ and write them in the guide with a path relative to the guide,
![Visual Forms window](Help/Images/visual-forms.png), so GitHub shows them too.  Each picture a page uses
is packed into the .chm; a missing one, or two different pictures with one name, fails the run.

The guide becomes one page per feature, with a contents tree, an index and full-text search.  The
pages are written to a temporary folder; only the .chm is kept.  The compiled file is decompiled
again and checked, so a missing page or picture, or a dead link, fails the run.
"""
import html
import os
import re
import shutil
import subprocess
import sys
import tempfile
import urllib.parse

HERE  = os.path.dirname(os.path.abspath(__file__))
ROOT  = os.path.dirname(HERE)
GUIDE = os.path.join(ROOT, 'Users Guide.md')
VERINC = os.path.join(ROOT, 'Source', 'version.inc')
CHM   = 'User Guide.chm'
IMAGE_TYPES = ('.png', '.jpg', '.jpeg', '.gif')
HHC   = r'C:\Program Files (x86)\HTML Help Workshop\hhc.exe'

# Sections kept as one page; every other section gets a page per feature.
WHOLE = {'Getting started', 'All features at a glance', 'Where to begin', 'When something goes wrong'}

# The CHM viewer hosts a LEGACY MSHTML engine: no CSS variables, rem units or flex.
CSS = """
body { margin:0; padding:20px 28px; color:#1a1a1a; background:#ffffff;
       font-family:"Segoe UI",Tahoma,sans-serif; font-size:16px; line-height:1.55; max-width:960px; }
h1 { font-size:26px; margin:0 0 10px; font-weight:600; }
h2 { font-size:20px; margin:26px 0 8px; padding-bottom:4px; font-weight:600; border-bottom:1px solid #d7dce2; }
h3 { font-size:17px; margin:20px 0 4px; font-weight:600; }
p { margin:.5em 0 .9em; }
li { margin:3px 0; }
code,pre { font-family:Consolas,"Courier New",monospace; background:#f2f5f8; font-size:14px; }
code { padding:1px 4px; }
pre { padding:10px 14px; border:1px solid #d7dce2; }
pre code { padding:0; }
table { border-collapse:collapse; width:100%; margin:10px 0 18px; }
th,td { text-align:left; padding:6px 9px; border:1px solid #d7dce2; vertical-align:top; font-size:15px; }
th { background:#f2f5f8; font-weight:600; }
a, a:visited { color:#1f5f8b; }
img { max-width:100%; border:1px solid #d7dce2; margin:6px 0 12px; }
.nav { margin-bottom:16px; padding-bottom:8px; border-bottom:1px solid #d7dce2; font-size:14px; }
.foot { margin-top:36px; padding-top:10px; border-top:1px solid #d7dce2; color:#55606e; font-size:13px; }
"""


def fail(text):
    sys.exit('genhelp: ' + text)


def write(path, text):
    """Everything is ASCII: pandoc --ascii for the pages, plain names in the project files."""
    with open(path, 'wb') as fh:
        fh.write(text.replace('\r\n', '\n').replace('\n', '\r\n').encode('ascii'))


def plain(fragment):
    return html.unescape(re.sub(r'<[^>]+>', '', fragment)).strip()


def esc(text):
    return html.escape(text).encode('ascii', 'xmlcharrefreplace').decode('ascii')


def version():
    """The version as the user sees it: major.feature.fix, then the release stage when there is one (4.0.0 Beta)."""
    with open(VERINC, encoding='utf-8-sig') as fh:
        text = fh.read()
    found = re.search(r"VersionNumber\s*=\s*'(\d+\.\d+\.\d+)", text)
    stage = re.search(r"VersionStage\s*=\s*'([^']*)'", text)
    if not found or not stage:
        fail('no VersionNumber or VersionStage in ' + VERINC)
    return (found.group(1) + ' ' + stage.group(1)).strip()


def split_at(text, level):
    """[(id, title, body)] for each <hN>; the text before the first heading is returned first."""
    parts = re.split(r'(<h%d id="[^"]*">.*?</h%d>)' % (level, level), text, flags=re.S)
    found = []
    for i in range(1, len(parts), 2):
        head = re.match(r'<h\d id="([^"]*)">(.*?)</h\d>', parts[i], re.S)
        found.append((head.group(1), plain(head.group(2)), parts[i + 1]))
    return parts[0], found


def gather_images(pages, guide):
    """Point each page's <img> at images/<name> and return {name: source file} for packing.

    A source is read relative to the guide's folder.  A picture that is missing, of a type the viewer may not
    show, or a second different file with the same name fails the run."""
    base = os.path.dirname(os.path.abspath(guide))
    found = {}

    def relink(match):
        src = html.unescape(match.group(2))
        if re.match(r'(https?|file|data):', src, re.I):
            fail('a picture must be a file beside the guide, not ' + src)
        path = os.path.normpath(os.path.join(base, urllib.parse.unquote(src)))
        name = os.path.basename(path).lower()
        if os.path.splitext(name)[1] not in IMAGE_TYPES:
            fail('not a picture type the viewer shows: ' + src)
        if not os.path.isfile(path):
            fail('missing picture: ' + src)
        if not re.fullmatch(r'[a-z0-9._-]+', name):
            fail('a picture name must be plain ASCII with no spaces: ' + src)
        if name in found and os.path.normcase(found[name]) != os.path.normcase(path):
            fail('two pictures named %s: %s and %s' % (name, found[name], path))
        found[name] = path
        return '%simages/%s%s' % (match.group(1), name, match.group(3))

    pages = {n: (t, re.sub(r'(<img\b[^>]*?\ssrc=")([^"]+)(")', relink, b)) for n, (t, b) in pages.items()}
    return pages, found


def raise_headings(text):
    """h3/h4 become h2/h3 inside a page whose own title is the h1."""
    return re.sub(r'(</?h)([3-6])', lambda m: m.group(1) + str(int(m.group(2)) - 1), text)


def build_pages(ver, guide):
    """Return ({file: (title, body)}, tree) where tree is [(title, file, [(title, file)])]."""
    run = subprocess.run(['pandoc', '-f', 'gfm', '-t', 'html', '--ascii', '--wrap=none', guide],
                         capture_output=True, text=True, encoding='utf-8')
    if run.returncode:
        fail('pandoc: ' + run.stderr[:400])
    text = re.sub(r'<colgroup>.*?</colgroup>', '', run.stdout, flags=re.S)
    _, tops = split_at(text, 1)
    intro, sections = split_at(tops[0][2], 2)
    intro = re.sub(r'<hr\s*/?>', '', intro)

    pages, tree, used = {}, [], set()

    def add(anchor, title, body):
        name = re.sub(r'[^a-z0-9]+', '-', anchor.lower()).strip('-') + '.html'
        if name in used:
            fail('two pages named ' + name)
        used.add(name)
        pages[name] = (title, '<h1 id="%s">%s</h1>\n%s' % (anchor, esc(title), body))
        return name

    for anchor, title, body in sections:
        if title in ('Contents', 'Table of Contents'):
            continue
        if title in WHOLE:
            tree.append((title, add(anchor, title, raise_headings(body)), []))
            continue
        lead, feats = split_at(body, 3)
        kids = [(t, add(a, t, raise_headings(raise_headings(b)))) for a, t, b in feats]
        links = ''.join('<li><a href="%s">%s</a></li>\n' % (f, esc(t)) for t, f in kids)
        tree.append((title, add(anchor, title, lead + '<ul>\n%s</ul>' % links), kids))

    rows = ''.join('<li><a href="%s">%s</a></li>\n' % (f, esc(t)) for t, f, _ in tree)
    pages['index.html'] = ('DDevExtensions Users Guide',
                           '<h1>DDevExtensions %s Users Guide</h1>\n%s\n<h2>Contents</h2>\n<ul>\n%s</ul>'
                           % (ver, intro, rows))

    # A "#heading" link now has to name the page that holds the heading.
    where = {}
    for name, (_, body) in pages.items():
        for anchor in re.findall(r' id="([^"]+)"', body):
            where[anchor] = name

    def relink(match):
        anchor = html.unescape(match.group(1))
        if anchor not in where:
            fail('dead link #' + anchor)
        return 'href="%s#%s"' % (where[anchor], anchor)

    return {n: (t, re.sub(r'href="#([^"]+)"', relink, b)) for n, (t, b) in pages.items()}, tree


def page(title, body, ver):
    return """<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8">
<meta http-equiv="X-UA-Compatible" content="IE=edge">
<title>%s</title><link rel="stylesheet" href="style.css"></head><body>
<div class="nav"><a href="index.html">Contents</a> &nbsp;|&nbsp;
<a href="all-features-at-a-glance.html">All features</a> &nbsp;|&nbsp;
<a href="when-something-goes-wrong.html">When something goes wrong</a></div>
%s
<div class="foot">DDevExtensions %s</div>
</body></html>""" % (esc(title), body, ver)


def sitemap(items):
    """items: [(title, file, [children])] as a HTML Help contents or index file."""
    def entry(title, name):
        return ('<LI><OBJECT type="text/sitemap"><param name="Name" value="%s">'
                '<param name="Local" value="%s"></OBJECT>' % (esc(title), name))
    out = ['<!DOCTYPE HTML PUBLIC "-//IETF//DTD HTML//EN"><HTML><BODY><UL>']
    for title, name, kids in items:
        out.append(entry(title, name))
        if kids:
            out += ['<UL>'] + [entry(t, f) for t, f in kids] + ['</UL>']
    return '\n'.join(out + ['</UL></BODY></HTML>'])


def check(chm, pages, images, folder):
    """Decompile the result: every page and picture is in it, every link names a page and a heading in it, and
    every picture a page shows is in it byte for byte.  Returns (links, pictures shown)."""
    out = os.path.join(folder, 'check')
    os.makedirs(out)
    subprocess.run([r'C:\Windows\hh.exe', '-decompile', out, chm], timeout=60)
    got = {}
    for name in pages:
        path = os.path.join(out, name)
        if not os.path.isfile(path):
            fail('not in the compiled file: ' + name)
        with open(path, encoding='utf-8') as fh:
            got[name] = fh.read()
    count = 0
    for name, text in got.items():
        for link in re.findall(r'href="([^"]+)"', text):
            target, _, anchor = link.partition('#')
            if re.match(r'(https?|mailto):', link) or target == 'style.css':
                continue
            count += 1
            if target not in got or (anchor and ' id="%s"' % anchor not in got[target]):
                fail('dead link in %s: %s' % (name, link))
    for name, path in images.items():
        packed = os.path.join(out, 'images', name)
        if not os.path.isfile(packed):
            fail('picture not in the compiled file: ' + name)
        with open(packed, 'rb') as a, open(path, 'rb') as b:
            if a.read() != b.read():
                fail('picture changed in the compiled file: ' + name)
    shown = 0
    for name, text in got.items():
        for src in re.findall(r'<img\b[^>]*?\ssrc="([^"]+)"', text):
            shown += 1
            if not os.path.isfile(os.path.join(out, *src.split('/'))):
                fail('missing picture in %s: %s' % (name, src))
    return count, shown


def main():
    if len(sys.argv) not in (1, 3):
        fail('usage: genhelp.py [<guide.md> <out.chm>]')
    if not shutil.which('pandoc'):
        fail('pandoc is not on the PATH ( https://pandoc.org )')
    if not os.path.isfile(HHC):
        fail('Microsoft HTML Help Workshop is not installed: no ' + HHC)
    guide, target = (sys.argv[1], os.path.abspath(sys.argv[2])) if len(sys.argv) == 3 else (GUIDE, os.path.join(HERE, CHM))
    ver = version()
    pages, tree = build_pages(ver, guide)
    pages, images = gather_images(pages, guide)
    with tempfile.TemporaryDirectory() as work:
        if images:
            os.makedirs(os.path.join(work, 'images'))
        for name, path in images.items():
            shutil.copyfile(path, os.path.join(work, 'images', name))
        for name, (title, body) in pages.items():
            write(os.path.join(work, name), page(title, body, ver))
        write(os.path.join(work, 'style.css'), CSS)
        write(os.path.join(work, 'guide.hhc'), sitemap([('DDevExtensions Users Guide', 'index.html', [])] + tree))
        flat = [(t, f, []) for t, f, _ in tree] + [(t, f, []) for _, _, kids in tree for t, f in kids]
        write(os.path.join(work, 'guide.hhk'), sitemap(sorted(flat, key=lambda i: i[0].lower())))
        write(os.path.join(work, 'guide.hhp'), """[OPTIONS]
Compatibility=1.1 or later
Compiled file=guide.chm
Contents file=guide.hhc
Index file=guide.hhk
Default topic=index.html
Default Window=guide
Display compile progress=No
Full-text search=Yes
Language=0xc09 English (Australia)
Title=DDevExtensions %s Users Guide

[WINDOWS]
guide="DDevExtensions %s Users Guide","guide.hhc","guide.hhk","index.html","index.html",,,,,0x63520,420,0x304e,[80,60,1400,900],,,,,,,0

[FILES]
%s
style.css
""" % (ver, ver, '\n'.join(list(pages) + ['images\\' + n for n in images])))
        run = subprocess.run([HHC, 'guide.hhp'], cwd=work, capture_output=True, text=True, errors='replace')
        built = os.path.join(work, 'guide.chm')
        # hhc.exe returns 1 for success, so its messages and the file decide.
        if not os.path.isfile(built) or re.search(r'HHC\d+: (Error|Warning)', run.stdout):
            fail('hhc.exe:\n' + run.stdout[-2000:])
        links, shown = check(built, pages, images, work)
        shutil.copyfile(built, target)
    print('%s: version %s, %d pages, %d links checked, %d pictures ( %d shown ), %d bytes'
          % (os.path.basename(target), ver, len(pages), links, len(images), shown, os.path.getsize(target)))


if __name__ == '__main__':
    main()
