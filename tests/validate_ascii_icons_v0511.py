"""Validate that TBDb's zone icons are native printable ASCII Art."""
from pathlib import Path
import re
import sys

source_path = Path(sys.argv[1] if len(sys.argv) > 1 else "Global.lua")
source = source_path.read_text(encoding="utf-8")
start = source.find("local ASCII_ZONE_ICONS = {")
end = source.find("\n}\n\nlocal function ascii_art", start)
if start < 0 or end < 0:
    raise SystemExit("ASCII_ZONE_ICONS table was not found")
block = source[start:end]
keys = re.findall(r"^\s*([a-z_]+)\s*=\s*\{", block, re.MULTILINE)
expected = {
    "deck", "cemetery", "innovation", "invocation", "extras", "field",
    "track", "map", "terrain", "shop", "coin", "skull", "evolve",
    "buy", "damage", "hand", "enemy", "action",
}
missing = sorted(expected - set(keys))
if missing:
    raise SystemExit("Missing icon definitions: " + ", ".join(missing))

literals = re.findall(r'"((?:\\.|[^"\\])*)"', block)
if not literals:
    raise SystemExit("No ASCII art strings were found")
for literal in literals:
    if any(ord(ch) < 32 or ord(ch) > 126 for ch in literal):
        raise SystemExit("Non-printable or non-ASCII character found in icon art: " + repr(literal))

for key in ("deck", "cemetery", "innovation", "invocation", "extras", "map", "terrain"):
    if f'ascii_zone_label("{key}"' not in source:
        raise SystemExit(f"Icon '{key}' is defined but not attached to its physical zone")
for key in ("evolve", "coin", "buy", "skull", "damage"):
    if f'ascii_art("{key}")' not in source:
        raise SystemExit(f"Action icon '{key}' is not attached to a physical action")

if 'label=ascii_art("field")' not in source or 'label=ascii_art("track")' not in source:
    raise SystemExit("Field and Track headings must render their own ASCII icons")
if "TBDb FIELD HQ" not in source or "AUXÍLIO DA MESA" not in source:
    raise SystemExit("Auxiliary HUD must retain its title and field-manual identity")
if "[!!!]" not in source or "[$$]" not in source or "[>>>]" not in source:
    raise SystemExit("Five phase HUD must keep ASCII symbolic markers")

print(f"ASCII ICONS PASS: {len(expected)} definitions, {len(literals)} printable ASCII art rows, all zones/actions wired.")