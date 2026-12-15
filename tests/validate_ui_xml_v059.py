"""Validate the embedded Tabletop Simulator Custom UI XML in Global.lua."""
from pathlib import Path
import re
import sys
import xml.etree.ElementTree as ET

source_path = Path(sys.argv[1] if len(sys.argv) > 1 else "Global.lua")
source = source_path.read_text(encoding="utf-8")
match = re.search(r"local UI_XML = \[\[(.*?)\]\]", source, re.DOTALL)
if not match:
    raise SystemExit("UI XML block not found")

root = ET.fromstring(match.group(1))
if root.tag != "Panel" or root.attrib.get("id") != "tbdb_root":
    raise SystemExit("UI XML must have exactly one tbdb_root Panel root")

nodes = list(root.iter())
ids = [node.attrib["id"] for node in nodes if "id" in node.attrib]
if len(ids) != len(set(ids)):
    raise SystemExit("Duplicate UI element IDs found")

buttons = [node for node in nodes if node.tag == "Button"]
phase_ids = {
    "tbdb_damage", "tbdb_income", "tbdb_close_finance", "tbdb_move", "tbdb_end"
}
phase_count = sum(node.attrib.get("id") in phase_ids for node in buttons)
if phase_count != 5:
    raise SystemExit(f"Expected exactly 5 phase buttons; found {phase_count}")

if not any(node.attrib.get("id") == "tbdb_deck_panel" for node in nodes):
    raise SystemExit("Deck inventory panel is not inside the UI root")
if not any(node.attrib.get("id") == "tbdb_deck_scroll" for node in nodes):
    raise SystemExit("Scrollable deck inventory is missing")

print(
    f"UI XML PASS: one root, {len(nodes)} elements, {len(ids)} unique IDs, "
    f"{len(buttons)} buttons ({phase_count} phase buttons)."
)