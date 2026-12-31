# SPDX-License-Identifier: 0BSD
"""Authoring only. Compile local encounter slots into a Place's static binding."""
import json
import math
import re
import covered

LIMIT = 16  # One native encounter cohort. The world shares 256 authored records.
STATES = ("awake", "seated", "lying")


def require(ok, message):
    if not ok:
        raise ValueError(message)


def label(text):
    return isinstance(text, str) and text == text.strip() and text.isprintable() and 0 < len(text.encode()) <= 96


def integer(value, low, high):
    return type(value) is int and low <= value <= high


def sheet(home, preview=False):
    path = home / "encounters.json"
    if preview and (home / "encounters.preview.json").exists():
        path = home / "encounters.preview.json"
    require(path.resolve() == path, f"Redirected encounter sheet {path}")
    if not path.exists():
        return None
    data = json.loads(path.read_bytes())
    require(isinstance(data, dict) and integer(data.get("schema"), 1, 1)
            and data.get("license") == "CC0-1.0", "Invalid encounter sheet")
    if "peaceful" in data:
        require(set(data) == {"schema", "license", "peaceful"} and label(data["peaceful"]),
                "Explain the intentionally empty site and omit residents")
        return {"peaceful": data["peaceful"]}
    rows = data.get("residents")
    require(set(data) == {"schema", "license", "residents"} and isinstance(rows, list)
            and 1 <= len(rows) <= LIMIT, "Expected 1 to 16 residents or an explicit peaceful reason")
    slots = set()
    for row in rows:
        require(isinstance(row, dict) and set(row) == {"slot", "area", "state", "at", "yaw", "chance"},
                "Residents require slot, area, state, at, yaw and chance")
        require(integer(row["slot"], 1, 255) and row["slot"] not in slots, "Duplicate or invalid resident slot")
        slots.add(row["slot"])
        require(label(row["area"]) and row["state"] in STATES, "Invalid resident area or state")
        point = row["at"]
        require(isinstance(point, list) and len(point) == 3 and all(
            type(n) in (float, int) and -96 <= n <= 96 for n in point)
            and point[1] == int(point[1]), "Use local floor coordinates for the feet")
        require(integer(row["yaw"], -180, 180) and integer(row["chance"], 1, 100),
                "Use integer degrees and a 1..100 percent chance")
    return {"residents": sorted(rows, key=lambda row: row["slot"])}


def check_space(plan, prefab, home):
    """Check standing clearance even for a sleeping resident. Godot checks exact meshes and clips."""
    if not plan or "peaceful" in plan:
        return
    words = re.search(rb"^records = PackedInt32Array\(([^)]*)\)", prefab, re.M)
    require(words, "Missing encounter prefab")
    values = iter(map(int, words[1].split(b",")))
    cells = {(x, y, z): w for x, y, z, w in zip(*[values]*4, strict=True)}
    path = home / "reservations.json"
    reservations = json.loads(path.read_bytes())["clearances"] if path.is_file() else []
    others = []
    for row in plan["residents"]:
        x, y, z = row["at"]
        where = f"{home.name} {row['area']} slot {row['slot']}"
        radius = .32
        for i in range(math.floor(x-radius), math.floor(x+radius)+1):
            for j in range(math.floor(z-radius), math.floor(z+radius)+1):
                word = cells.get((i, y-1, j), 0)
                # Full blocks and the installed Town & Yard horizontal top plate.
                require(covered.full_cube(word) or 0xb80 <= word < 0xc00,
                        f"{where} needs a supported flat floor, clear of stairs")
                require((i,y,j) not in cells and (i,y+1,j) not in cells,
                        f"{where} intersects blocks or has no standing clearance")
        for a,b,c in others:
            require(abs(y-b) >= 2 or math.hypot(x-a,z-c) >= 1.5, f"{where} overlaps another resident")
        others.append(row["at"])
        for box in reservations:
            require(any(v+hi <= start or v-lo >= start+size for v,lo,hi,start,size in
                        zip(row["at"], (radius,0,radius), (radius,1.8,radius), box["min"], box["size"], strict=True)),
                    f"{where} intersects {box['name']}")


def notice(plan):
    if plan is None:
        return "MISSING encounters. Add residents or explain peaceful intent in encounters.json."
    if "peaceful" in plan:
        return "INTENTIONALLY EMPTY - " + plan["peaceful"]
    rows = plan["residents"]
    counts = [f"{sum(r['state'] == state for r in rows)} {state}" for state in STATES]
    return "Encounters - " + ", ".join(counts) + f", {sum(r['chance'] < 100 for r in rows)} optional"
