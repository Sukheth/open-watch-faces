#!/usr/bin/env python3
"""Render a glyph subset of a TrueType/OpenType font into a Connect IQ bitmap font.

Connect IQ custom fonts are BMFont text descriptors (.fnt) plus a PNG atlas.
This script produces both from a font file, so a face can keep its font
reproducible instead of committing hand-exported atlases.

Example:
    scripts/gen_font.py --ttf faces/meridian/fonts-src/SquadaOne-Regular.ttf \\
        --out faces/meridian/resources/fonts/block_big \\
        --cap-height 112 --chars 0123456789

Line metrics are fitted to the chosen glyphs, so TEXT_JUSTIFY_VCENTER centres
the visible glyphs rather than the font's full ascent/descent box.

Requires Pillow (pip install pillow). Only use fonts whose licence allows
redistribution of derived bitmaps (for example SIL OFL), and keep the licence
text next to the font file.
"""

import argparse
import sys
from pathlib import Path

try:
    from PIL import Image, ImageDraw, ImageFont
except ImportError:
    sys.exit("gen_font.py needs Pillow: pip install pillow")

ATLAS_WIDTH = 1024
PAD = 1  # transparent border kept around each glyph for antialiased edges
GAP = 1  # spacing between glyphs in the atlas
SPACE_FALLBACK = 0.3  # space advance as a fraction of cap height, if the font has none


def fit_size(ttf, cap_height, reference):
    """Find the point size at which `reference` is exactly cap_height pixels tall."""
    size = max(4, int(cap_height * 1.4))
    for _ in range(12):
        font = ImageFont.truetype(str(ttf), size)
        left, top, right, bottom = font.getbbox(reference)
        height = bottom - top
        if height == cap_height:
            break
        new_size = max(4, round(size * cap_height / max(1, height)))
        if new_size == size:
            size += 1 if height < cap_height else -1
        else:
            size = new_size
    return ImageFont.truetype(str(ttf), size), size


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--ttf", required=True, type=Path, help="source .ttf or .otf file")
    parser.add_argument("--out", required=True, type=Path, help="output path without extension")
    parser.add_argument("--cap-height", required=True, type=int, help="height of the reference glyph in pixels")
    parser.add_argument("--chars", required=True, help="characters to include, e.g. '0123456789:'")
    parser.add_argument("--reference", default=None, help="glyph that defines cap height (default: first of --chars)")
    args = parser.parse_args()

    chars = list(dict.fromkeys(args.chars))  # de-duplicate, keep order
    reference = args.reference or next((c for c in chars if not c.isspace()), None)
    if reference is None:
        sys.exit("--chars must contain at least one visible character")

    font, size = fit_size(args.ttf, args.cap_height, reference)

    glyphs = []
    for ch in chars:
        left, top, right, bottom = font.getbbox(ch)
        advance = round(font.getlength(ch))
        if ch.isspace() or right <= left or bottom <= top:
            if advance <= 0:
                advance = round(args.cap_height * SPACE_FALLBACK)
            glyphs.append({"ch": ch, "empty": True, "advance": advance})
            continue
        glyphs.append({"ch": ch, "empty": False, "advance": advance,
                       "left": left, "top": top, "w": right - left, "h": bottom - top})

    visible = [g for g in glyphs if not g["empty"]]
    min_top = min(g["top"] for g in visible)
    max_bottom = max(g["top"] + g["h"] for g in visible)
    line_height = (max_bottom - min_top) + 2 * PAD

    # Lay glyphs out in rows.
    x = y = row_h = 0
    for g in glyphs:
        cell_w = (g["w"] if not g["empty"] else 1) + 2 * PAD
        cell_h = (g["h"] if not g["empty"] else 1) + 2 * PAD
        if x + cell_w > ATLAS_WIDTH:
            x, y, row_h = 0, y + row_h + GAP, 0
        g.update(x=x, y=y, cell_w=cell_w, cell_h=cell_h)
        x += cell_w + GAP
        row_h = max(row_h, cell_h)
    atlas_h = y + row_h

    atlas = Image.new("RGBA", (ATLAS_WIDTH, atlas_h), (255, 255, 255, 0))
    for g in visible:
        mask = Image.new("L", (g["cell_w"], g["cell_h"]), 0)
        ImageDraw.Draw(mask).text((PAD - g["left"], PAD - g["top"]), g["ch"], font=font, fill=255)
        white = Image.new("RGBA", mask.size, (255, 255, 255, 255))
        atlas.paste(white, (g["x"], g["y"]), mask)

    args.out.parent.mkdir(parents=True, exist_ok=True)
    png_path = args.out.with_suffix(".png")
    fnt_path = args.out.with_suffix(".fnt")
    atlas.save(png_path, optimize=True)

    lines = [
        f'info face="{args.out.name}" size={size} bold=0 italic=0 charset="" unicode=1 '
        f"stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing={GAP},{GAP}",
        f"common lineHeight={line_height} base={line_height} scaleW={ATLAS_WIDTH} scaleH={atlas_h} pages=1 packed=0",
        f'page id=0 file="{png_path.name}"',
        f"chars count={len(glyphs)}",
    ]
    for g in glyphs:
        if g["empty"]:
            xoffset, yoffset = 0, 0
        else:
            xoffset, yoffset = g["left"] - PAD, g["top"] - min_top
        lines.append(
            f'char id={ord(g["ch"])} x={g["x"]} y={g["y"]} width={g["cell_w"]} height={g["cell_h"]} '
            f'xoffset={xoffset} yoffset={yoffset} xadvance={g["advance"]} page=0 chnl=15'
        )
    fnt_path.write_text("\n".join(lines) + "\n")
    print(f"{fnt_path}  ({len(glyphs)} glyphs, size {size}, line height {line_height}, atlas {ATLAS_WIDTH}x{atlas_h})")


if __name__ == "__main__":
    main()
