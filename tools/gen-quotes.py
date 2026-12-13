#!/usr/bin/env python3
"""Bake quotes.txt into source/PresetQuotes.mc.

quotes.txt holds the built-in quote rotation, one quote per line (blank lines
and lines starting with # are skipped). Run from anywhere; writes
source/PresetQuotes.mc next to this project's other sources.
"""

import pathlib
import sys

root = pathlib.Path(__file__).resolve().parent.parent
src = root / "quotes.txt"
out = root / "source" / "PresetQuotes.mc"

if not src.is_file():
    sys.exit(f"gen-quotes: missing {src}")

quotes = []
for line in src.read_text(encoding="utf-8").splitlines():
    line = line.strip()
    if not line or line.startswith("#"):
        continue
    quotes.append(line)

if not quotes:
    sys.exit(f"gen-quotes: {src} has no quotes")


def escape(text):
    return text.replace("\\", "\\\\").replace('"', '\\"')


lines = [
    "// Generated from quotes.txt by tools/gen-quotes.py; do not edit.",
    "// Add or change quotes in quotes.txt and rebuild.",
    "using Toybox.Lang;",
    "",
    "class PresetQuotes {",
    "    static var LIST as Lang.Array<Lang.String> = [",
]
lines += [f'        "{escape(q)}",' for q in quotes]
lines += ["    ];", "}", ""]

out.write_text("\n".join(lines), encoding="utf-8")
print(f"gen-quotes: {len(quotes)} quote(s) from quotes.txt -> source/PresetQuotes.mc")
