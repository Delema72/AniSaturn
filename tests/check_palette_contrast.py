"""Portable regression check: palette foreground text against solid surfaces.

The live Liquid Glass material also needs visual verification over moving art;
this test intentionally does not claim to measure translucent compositing.
"""
from pathlib import Path
import re

source = (Path(__file__).resolve().parents[1] / "src/Misc/AppColor.mm").read_text()

def luminance(rgb: int) -> float:
    channels = [((rgb >> shift) & 255) / 255 for shift in (16, 8, 0)]
    channels = [v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4 for v in channels]
    return sum(a * b for a, b in zip(channels, (.2126, .7152, .0722)))

def contrast(a: int, b: int) -> float:
    light, dark = sorted((luminance(a), luminance(b)), reverse=True)
    return (light + .05) / (dark + .05)

for mode in ("Night", "Day"):
    content = re.search(r"static const AniPaletteColors\s+" + mode + r"\[\]\s*=\s*\{(.*?)\};", source, re.S)
    assert content, f"Missing {mode} palette values"
    rows = re.findall(r"\{([^}]+)\}", content[1])
    assert len(rows) >= 5, f"Missing palette choices in {mode}"
    distinct = set()
    for i, row in enumerate(rows):
        values = [int(value, 16) for value in re.findall(r"0x[0-9A-Fa-f]+", row)]
        assert len(values) == 8
        background, surface, elevated, primary, glow, text, secondary, shy = values
        distinct.add((background, surface, primary))
        minimum = min(contrast(fg, bg) for fg in (primary, text, secondary, shy) for bg in (background, surface, elevated))
        assert minimum >= 4.5, (mode, i, minimum)
        print(f"{mode} palette {i}: minimum text contrast {minimum:.2f}:1")
    assert len(distinct) == len(rows), f"Duplicate palettes in {mode}"
