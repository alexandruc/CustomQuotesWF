#!/usr/bin/env python3
"""Generate per-device launcher icons from art/launcher_icon_master.png.

Each Connect IQ device declares its own launcher-icon pixel size (40/54/60/65/70
across the current product list); a size mismatch makes monkeyc scale the image
and print a warning. This writes one native-size LauncherIcon per class into
resources-launcher/<size>/, which monkey.jungle appends per device.

Run from the project root after changing the master art:
    python3 tools/gen-icons.py          # needs Pillow

The generated PNGs and drawables.xml files are committed, so a normal build
does not need Python or Pillow.
"""

import pathlib

try:
    from PIL import Image
except ImportError:  # pragma: no cover - dev tool only
    raise SystemExit("Pillow is required: pip install pillow")

ROOT = pathlib.Path(__file__).resolve().parent.parent
MASTER = ROOT / "art" / "launcher_icon_master.png"
OUT = ROOT / "resources-launcher"
SIZES = (40, 54, 60, 65, 70)

DRAWABLES = (
    '<?xml version="1.0" encoding="utf-8"?>\n'
    "<drawables>\n"
    '    <bitmap id="LauncherIcon" filename="launcher_icon.png" dithering="none"/>\n'
    "</drawables>\n"
)


def main() -> None:
    master = Image.open(MASTER).convert("RGBA")
    for size in SIZES:
        directory = OUT / str(size) / "drawables"
        directory.mkdir(parents=True, exist_ok=True)
        master.resize((size, size), Image.LANCZOS).save(directory / "launcher_icon.png")
        (directory / "drawables.xml").write_text(DRAWABLES)
        print(f"{directory / 'launcher_icon.png'}  {size}x{size}")


if __name__ == "__main__":
    main()
