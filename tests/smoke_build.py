import pathlib, re

ROOT = pathlib.Path(__file__).resolve().parent.parent
MAIN = (ROOT / "main.lua").read_text(encoding="utf-8")
FREE = (ROOT / "main_free.lua").read_text(encoding="utf-8")
UI   = (ROOT / "src" / "10_ui_builder.lua").read_text(encoding="utf-8")

assert 'Version        = "1.5"' in MAIN, "Missing Version 1.5 in main.lua"
assert 'Edition        = "Premium"' in MAIN, "Missing Premium Edition in main.lua"
assert 'AllowInstaKill = true' in MAIN, "Missing AllowInstaKill=true in main.lua"
assert 'Edition        = "Free"' in FREE, "Missing Free Edition in main_free.lua"
assert 'AllowInstaKill = false' in FREE, "Missing AllowInstaKill=false in main_free.lua"
assert '[134359460940511]' in MAIN, "Missing verified PlaceId 134359460940511"
assert 'version = 86' in MAIN, "Missing verified PlaceVersion 86"

# Verify zero raw '<' or '&' inside Obsidian Tooltip strings (prevents RichText parse errors)
for m in re.finditer(r'Tooltip\s*=\s*"([^"]*)"', UI):
    tip = m.group(1)
    assert "<" not in tip and "&" not in tip, f"Unsafe RichText char in Tooltip: {tip}"

print("PASS: shinobiorigins v1.5 Premium + Free bundles, Version Guard & Tooltip RichText safety OK")
