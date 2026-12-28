#!/usr/bin/env python3
"""Regenerates `assets/ui-font.ttf`, the CJK-capable UI font shipped with Axiom.

The game draws its UI with raylib, whose built-in font only covers ASCII. The
UI instead loads a small subset of Noto Sans SC SemiBold that contains exactly
the glyphs used by the localised strings in `Axiom/*.lean` and `Main.lean`
(plus printable ASCII for numbers, coordinates and the FPS counter).

Usage:
    python3 scripts/ui-font.py /path/to/NotoSansSC[wght].ttf

The source is the variable font from https://github.com/google/fonts
(ofl/notosanssc). Requires `fonttools` (pip install fonttools). The script:

  1. scans the Lean sources for every non-ASCII character,
  2. pins the variable font to wght=600 (SemiBold),
  3. normalises the vertical metrics to a 1.05 em line box so raylib's
     `LoadFontEx` renders CJK glyphs at their nominal pixel size,
  4. writes the subset to assets/ui-font.ttf (OFL-1.1, see assets/OFL.txt).
"""
import glob
import io
import os
import re
import sys

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "ui-font.ttf")
WEIGHT = 600
ASCENT = 900
DESCENT = -150


STRING_LITERAL = re.compile(r'"((?:[^"\\]|\\.)*)"')


def used_characters():
    """Printable ASCII plus every non-ASCII character inside a Lean string literal."""
    chars = {chr(c) for c in range(32, 127)}
    sources = sorted(glob.glob(os.path.join(ROOT, "Axiom", "*.lean")))
    sources.append(os.path.join(ROOT, "Main.lean"))
    for path in sources:
        text = io.open(path, encoding="utf-8").read()
        for literal in STRING_LITERAL.findall(text):
            chars.update(c for c in literal if ord(c) > 126)
    return chars


def main():
    if len(sys.argv) != 2:
        sys.exit("usage: ui-font.py /path/to/NotoSansSC[wght].ttf")
    chars = used_characters()
    font = TTFont(sys.argv[1])

    options = subset.Options()
    options.layout_features = []
    options.drop_tables += [
        "BASE", "GDEF", "GPOS", "GSUB", "STAT", "HVAR", "avar",
        "vhea", "vmtx", "gasp",
    ]
    options.name_IDs = ["*"]
    options.notdef_outline = True
    subsetter = subset.Subsetter(options)
    subsetter.populate(unicodes=[ord(c) for c in chars])
    subsetter.subset(font)

    font = instantiateVariableFont(font, {"wght": WEIGHT}, inplace=False)
    font["OS/2"].usWeightClass = WEIGHT
    # The subset no longer carries STAT, so name the static instance by hand.
    names = {1: "Noto Sans SC", 2: "SemiBold", 4: "Noto Sans SC SemiBold",
             6: "NotoSansSC-SemiBold", 16: "Noto Sans SC", 17: "SemiBold"}
    for rec in font["name"].names:
        if rec.nameID in names:
            rec.string = names[rec.nameID].encode(rec.getEncoding(), errors="replace")
    font["hhea"].ascent = ASCENT
    font["hhea"].descent = DESCENT
    font["hhea"].lineGap = 0
    font["OS/2"].sTypoAscender = ASCENT
    font["OS/2"].sTypoDescender = DESCENT
    font["OS/2"].sTypoLineGap = 0
    font["OS/2"].usWinAscent = ASCENT
    font["OS/2"].usWinDescent = -DESCENT

    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    font.save(OUT)

    cmap = TTFont(OUT).getBestCmap()
    missing = sorted(c for c in chars if ord(c) not in cmap)
    print(f"glyphs requested: {len(chars)}, missing: {missing}")
    print(f"wrote {OUT} ({os.path.getsize(OUT)} bytes)")
    if missing:
        sys.exit(1)


if __name__ == "__main__":
    main()
