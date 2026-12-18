#!/usr/bin/env python3
"""Validates files under /assets against the ASSET MANIFEST naming rules.

Exit code 1 if a file violates the contract. Missing assets are NOT an error
(the game uses generated placeholders); use --report to list what is still missing.
"""
import re
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent / "assets"
SNAKE = r"[a-z0-9]+(?:_[a-z0-9]+)*"

# (regex relative to assets/, expected PNG size or None)
RULES = [
    (rf"karts/{SNAKE}/kart_{SNAKE}\.glb", None),
    (rf"karts/{SNAKE}/kart_{SNAKE}_(albedo|normal|orm)\.png", None),
    (rf"characters/{SNAKE}/char_{SNAKE}\.glb", None),
    (r"characters/opa_hubert/deco_opa_hubert_combine\.glb", None),
    (r"characters/captain_kiesel/prop_kiesel_pebble\.glb", None),
    (r"characters/mia_matschbaum/deco_mia_branches\.glb", None),
    (r"characters/mia_matschbaum/prop_mia_nut\.glb", None),
    (rf"characters/{SNAKE}/char_{SNAKE}_portrait\.png", (512, 512)),
    (rf"characters/{SNAKE}/char_{SNAKE}_icon\.png", (128, 128)),
    (rf"tracks/{SNAKE}/[a-z0-9_]+\.glb", None),
    (rf"tracks/(?P<track_id>{SNAKE})/track_(?P=track_id)\.json", None),
    (rf"tracks/{SNAKE}/[a-z0-9_]+\.png", None),
    (r"vfx/vfx_comet_trail\.png", (2048, 2048)),
    (rf"vfx/vfx_{SNAKE}_sheet\.png", None),
    (rf"vfx/vfx_{SNAKE}_sheet\.json", None),
    (rf"vfx/onomatopoeia/ono_{SNAKE}\.png", None),
    (rf"decals/decal_{SNAKE}\.png", None),
    (rf"dirt/dirt_mask_{SNAKE}\.png", (1024, 1024)),
    (rf"ui/ui_{SNAKE}\.png", None),
    (rf"ui/mockups/mockup_{SNAKE}\.png", (1920, 1080)),
    (rf"ui/fonts/[A-Za-z0-9_\-]+\.(ttf|otf)", None),
    (rf"branding/steam_{SNAKE}_[0-9]+x[0-9]+\.png", None),
    (rf"items/item_{SNAKE}\.glb", None),
    (rf"items/item_{SNAKE}_icon\.png", (256, 256)),
    (rf"audio/sfx_{SNAKE}\.ogg", None),
    (rf"audio/music_{SNAKE}_{SNAKE}\.ogg", None),
    (rf"audio/voice_{SNAKE}_[0-9]+\.ogg", None),
    (rf"audio/horn_{SNAKE}_[1-3]\.ogg", None),
    (rf"steam/achievements/ach_{SNAKE}(_off)?\.png", (256, 256)),
    (rf"parts/part_(tires|spoiler)_{SNAKE}\.glb", None),
    (rf"parts/sticker_{SNAKE}\.png", (512, 512)),
    (rf"karts/{SNAKE}/kart_{SNAKE}_albedo_paint_{SNAKE}\.png", None),
    (r"ui/fonts/LICENSE_font_(title|body)\.txt", None),
]
IGNORE_SUFFIXES = {".import", ".gitkeep", ".md", ".uid"}  # note: .txt only allowed via RULES


def png_size(path: Path):
    with path.open("rb") as f:
        head = f.read(24)
    if head.startswith(b"version https://git-lfs"):
        return "lfs"  # pointer only (LFS content not checked out)
    if head[:8] != b"\x89PNG\r\n\x1a\n":
        return None
    return struct.unpack(">II", head[16:24])


def main() -> int:
    errors = []
    checked = 0
    for path in sorted(ROOT.rglob("*")):
        if not path.is_file() or path.name in IGNORE_SUFFIXES or path.suffix in IGNORE_SUFFIXES:
            continue
        rel = path.relative_to(ROOT).as_posix()
        checked += 1
        for pattern, size in RULES:
            if re.fullmatch(pattern, rel):
                if size and path.suffix == ".png":
                    actual = png_size(path)
                    if actual != "lfs" and actual != size:
                        errors.append(f"{rel}: expected {size[0]}x{size[1]}, got {actual}")
                break
        else:
            errors.append(f"{rel}: does not match any manifest pattern (lowercase snake_case?)")
    for e in errors:
        print("ERROR", e)
    print(f"{checked} asset files checked, {len(errors)} problems.")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
