"""Draws the Tools menu icons of DDevExtensions and compiles them into Source/MenuIcons.res.

Run it after changing a drawing:  python Tools/MenuIcons/make_icons.py
Needs Pillow, and brcc32 from RAD Studio 37.0.  Each icon is drawn on a 16 x 16 grid at 16 times the size and scaled
down, once per size the IDE may ask for.  The colours are mid-tones that show on the IDE's light and dark themes.
"""
import os
import subprocess
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
SOURCE = os.path.normpath(os.path.join(HERE, '..', '..', 'Source'))
IMAGES = os.path.join(SOURCE, 'Images', 'Menu')
BRCC32 = r'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\brcc32.exe'
SIZES = (16, 20, 24, 32, 48)
OVER = 16

BLUE = (45, 125, 200, 255)
AMBER = (232, 165, 60, 255)
AMBER_DARK = (200, 132, 35, 255)
GREEN = (70, 165, 95, 255)
GREY = (125, 130, 138, 255)
YELLOW = (250, 215, 95, 255)


class Pen:
    """Draws in units of the 16 x 16 grid."""

    def __init__(self, size):
        self.k = size * OVER / 16.0
        self.image = Image.new('RGBA', (size * OVER, size * OVER), (0, 0, 0, 0))
        self.draw = ImageDraw.Draw(self.image)

    def box(self, x0, y0, x1, y1, colour, radius=0.0):
        k = self.k
        self.draw.rounded_rectangle((x0 * k, y0 * k, x1 * k - 1, y1 * k - 1), radius * k, fill=colour)

    def poly(self, points, colour):
        self.draw.polygon([(x * self.k, y * self.k) for x, y in points], fill=colour)

    def folder(self, x0, y0, x1, y1):
        self.box(x0, y0, x0 + (x1 - x0) * 0.45, y0 + 3, AMBER_DARK, 0.6)
        self.box(x0, y0 + 1.5, x1, y1, AMBER, 0.6)

    def arrow_down(self, x, y0, y1, colour):
        self.box(x - 0.75, y0, x + 0.75, y1 - 2, colour)
        self.poly(((x - 2.5, y1 - 3), (x + 2.5, y1 - 3), (x, y1)), colour)


def ddevextensions(p):
    """The column and plus of the DDevExtensions logo."""
    p.box(0, 1, 10, 3, GREY, 0.5)
    p.box(0, 13, 10, 15, GREY, 0.5)
    p.box(1, 3, 9, 13, GREY)
    p.box(2, 3, 4, 13, YELLOW)
    p.box(6, 3, 8, 13, YELLOW)
    p.box(10, 5, 16, 7, BLUE)
    p.box(12, 3, 14, 9, BLUE)


def path_sorter(p):
    """A folder over two lines of a list, and a down arrow."""
    p.folder(0, 1, 9, 9)
    p.box(0, 10.5, 9, 12, GREY)
    p.box(0, 13.5, 6, 15, GREY)
    p.arrow_down(13, 2, 14, BLUE)


def group_sorter(p):
    """Three projects in a list, and a down arrow."""
    for y, colour in ((1, GREEN), (6, AMBER), (11, BLUE)):
        p.box(0, y, 4, y + 4, colour, 0.6)
        p.box(5, y + 1, 9, y + 3, GREY)
    p.arrow_down(13, 2, 14, BLUE)


def path_compactor(p):
    """A folder between two arrows that press it together."""
    p.folder(3, 1, 13, 9.5)
    p.box(0, 12.25, 4.5, 13.75, BLUE)
    p.poly(((4, 10.5), (4, 15.5), (7.25, 13)), BLUE)
    p.box(11.5, 12.25, 16, 13.75, BLUE)
    p.poly(((12, 10.5), (12, 15.5), (8.75, 13)), BLUE)


def build_statistics(p):
    """Three bars of a chart."""
    p.box(1, 8, 5, 13, AMBER)
    p.box(6, 4, 10, 13, GREEN)
    p.box(11, 1, 15, 13, BLUE)
    p.box(0, 14, 16, 15, GREY)


ICONS = (
    ('DDEVEXTENSIONS', ddevextensions),
    ('PATHSORTER', path_sorter),
    ('GROUPSORTER', group_sorter),
    ('PATHCOMPACTOR', path_compactor),
    ('BUILDSTATISTICS', build_statistics),
)


def main():
    os.makedirs(IMAGES, exist_ok=True)
    lines = ['// Written by Tools/MenuIcons/make_icons.py']
    for name, paint in ICONS:
        for size in SIZES:
            pen = Pen(size)
            paint(pen)
            file = '%s_%d.png' % (name.lower(), size)
            pen.image.resize((size, size), Image.BOX).save(os.path.join(IMAGES, file), optimize=True)
            lines.append('MENU_%s_%d RCDATA "Images\\\\Menu\\\\%s"' % (name, size, file))
    with open(os.path.join(SOURCE, 'MenuIcons.rc'), 'w', newline='\r\n') as rc:
        rc.write('\n'.join(lines) + '\n')
    subprocess.run([BRCC32, '-foMenuIcons.res', 'MenuIcons.rc'], cwd=SOURCE, check=True, stdout=subprocess.DEVNULL)


if __name__ == '__main__':
    main()
