"""Download the SpriteLab walk-cycle sheets generated for Bosh'n Munchkins.

The game already runs without them (it falls back to a procedural bob). Once these
files exist in assets/sprites/, the hero and zombies automatically use the real
6-frame animations.

Uses the SpriteLab auth header configured for this project's MCP server in ~/.claude.json.
Run from the project root:  python3 tools/fetch_walk_cycles.py
"""
import json
import os
import urllib.request

PROJECT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHEETS = {
    "hero_armor_walk.png": "a0b12f2961a24c1baee246d9d92974cf",
    "hero_undies_walk.png": "ab767a09e62c4829ac12c323c0246c95",
    "hero_armor_walk8.png": "4c13c2ae7c4344f59b5782edb97af1ea",   # 8-frame two-leg walk
    "hero_undies_walk8.png": "8275c56f40414ad1a9ea2ce88427dd95",  # 8-frame two-leg walk
    "zombie_soldier_walk.png": "6975f57eaa69476ebd68da0ea4e6615b",
    "zombie_kid_run.png": "17cd10edbd234932a154474ed6eb6416",
    "crow_fly.png": "b346f2a6dd7f4e40a4211bffca2c909d",            # 6-frame wing flap (title screen)
}

cfg = json.load(open(os.path.expanduser("~/.claude.json")))
headers = cfg["projects"][PROJECT]["mcpServers"]["spritelab"]["headers"]
for name, sprite_id in SHEETS.items():
    url = f"https://spritelab.dev/api/v1/sprites/{sprite_id}/download?kind=sheet"
    data = urllib.request.urlopen(urllib.request.Request(url, headers=headers)).read()
    out = os.path.join(PROJECT, "assets", "sprites", name)
    with open(out, "wb") as f:
        f.write(data)
    print(f"saved {name} ({len(data)} bytes)")
