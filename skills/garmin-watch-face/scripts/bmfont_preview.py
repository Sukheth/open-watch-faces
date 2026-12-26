#!/usr/bin/env python3
"""Helpers for rendering a layout preview of a watch face without the simulator.

The Connect IQ simulator needs a desktop session. When there is none (CI, a
sandbox, a remote shell), mirror the face's drawing calls with these helpers to
check that text fits and nothing collides, at each screen size you support.

A preview is not a simulator capture: it proves layout, not behaviour. Label it
as a rendered preview wherever it is shown, and never present it as a
screenshot of the running face.

Usage, from a small script of your own:

    from bmfont_preview import Canvas, load_font

    c = Canvas(454)                       # round 454x454 screen
    big = load_font("faces/x/resources-round-454x454/fonts/time.fnt")
    c.text(227, 200, big, "08", "white", justify="right")     # like TEXT_JUSTIFY_RIGHT | VCENTER
    c.fill_rectangle(225, 108, 4, 260, (255, 122, 0))
    c.fill_circle(100, 300, 6, "white")
    c.save("preview.png")

Coordinates and sizes follow the Monkey C Dc calls (x, y, width, height;
circle centre and radius), so drawing code translates line for line. Integer
division in Monkey C is `//` here.

Requires Pillow.
"""

import re
from pathlib import Path

from PIL import Image, ImageDraw


def load_font(fnt_path):
    """Reads a BMFont text descriptor and its PNG atlas."""
    fnt_path = Path(fnt_path)
    chars, line_height, page = {}, 0, None
    for line in fnt_path.read_text().splitlines():
        numbers = {k: int(v) for k, v in re.findall(r"(\w+)=(-?\d+)", line)}
        if line.startswith("common"):
            line_height = numbers["lineHeight"]
        elif line.startswith("page"):
            page = re.search(r'file="([^"]+)"', line).group(1)
        elif line.startswith("char "):
            chars[numbers["id"]] = numbers
    return {"chars": chars, "line_height": line_height, "atlas": Image.open(fnt_path.parent / page).convert("RGBA")}


class Canvas:
    """A black screen with Dc-like drawing calls."""

    def __init__(self, width, height=None, round_screen=True):
        self.width, self.height = width, height or width
        self.round_screen = round_screen
        self.image = Image.new("RGB", (self.width, self.height), "black")
        self.draw = ImageDraw.Draw(self.image)

    def text_width(self, font, text):
        """Same as Dc.getTextWidthInPixels."""
        return sum(font["chars"][ord(ch)]["xadvance"] for ch in text)

    def text(self, x, y, font, text, color, justify="left", vcenter=True):
        """Dc.drawText with a bitmap font. vcenter mirrors TEXT_JUSTIFY_VCENTER."""
        width = self.text_width(font, text)
        pen = x - width if justify == "right" else x - width // 2 if justify == "center" else x
        top = y - font["line_height"] // 2 if vcenter else y
        for ch in text:
            glyph = font["chars"][ord(ch)]
            tile = font["atlas"].crop((glyph["x"], glyph["y"], glyph["x"] + glyph["width"], glyph["y"] + glyph["height"]))
            self.image.paste(color, (pen + glyph["xoffset"], top + glyph["yoffset"]), tile.split()[-1])
            pen += glyph["xadvance"]

    def fill_rectangle(self, x, y, w, h, color):
        self.draw.rectangle((x, y, x + w - 1, y + h - 1), fill=color)

    def fill_circle(self, x, y, r, color):
        self.draw.ellipse((x - r, y - r, x + r, y + r), fill=color)

    def fill_ellipse(self, x, y, a, b, color):
        self.draw.ellipse((x - a, y - b, x + a, y + b), fill=color)

    def fill_polygon(self, points, color):
        self.draw.polygon([tuple(p) for p in points], fill=color)

    def line(self, x1, y1, x2, y2, color, pen=1):
        self.draw.line((x1, y1, x2, y2), fill=color, width=pen)

    def lit_fraction(self):
        """Share of pixels that are not black. For an always-on view on AMOLED
        this must stay under 0.10; measure it over the round screen area."""
        pixels = self.image.getdata()
        lit = sum(1 for p in pixels if p != (0, 0, 0))
        area = 3.14159 * (self.width / 2) ** 2 if self.round_screen else self.width * self.height
        return lit / area

    def save(self, path, surround=(28, 28, 28)):
        """Writes the PNG, masking a round screen to a circle."""
        out = self.image
        if self.round_screen:
            mask = Image.new("L", self.image.size, 0)
            ImageDraw.Draw(mask).ellipse((0, 0, self.width - 1, self.height - 1), fill=255)
            out = Image.new("RGB", self.image.size, surround)
            out.paste(self.image, (0, 0), mask)
        out.save(path, optimize=True)
