# SPDX-License-Identifier: 0BSD
"""Reject missing or stale world prop and vehicle bakes before export."""
from hashlib import sha256
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PROPS = "addons/structures/props/"
SUV = "addons/tf_ranger/assets/"
CATALOG = "authoring/clyoan/catalog.json"


def check(root=ROOT):
    def verify(path, expected):
        if sha256((root / path).read_bytes()).hexdigest() != expected:
            raise ValueError("Stale world art input or output: " + path)

    record = json.loads((root / PROPS / "manifest.json").read_bytes())
    verify("tests/bake_world_props.gd", record["builder"])
    verify(CATALOG, record["catalog"])
    verify(PROPS + "hinge.json", record["hinge"])
    curves = json.loads((root / PROPS / "hinge.json").read_bytes())
    for name, start, end in (("open_curve", 0, 1), ("close_curve", 1, 0)):
        values = curves[name]
        if (len(values) != 140 or values[1] != start or values[-1] != end
                or any(abs(t - i / 60) > 1e-6 for i, t in enumerate(values[::2]))
                or not all(0 <= v <= 1 for v in values[1::2])):
            raise ValueError("Unexpected native door timing: " + name)

    catalog = json.loads((root / CATALOG).read_bytes())
    for package in catalog["packages"]:
        if package["folder"] in ("props", "vehicles"):
            for model in package["models"]:
                verify(model["path"], model["sha256"])
            for path, digest in package["notices"].items():
                verify(path, digest)

    required = {PROPS + name + ".res" for name in
                ("chair", "chest", "door", "shelf", "table", "walnut", "cedar")}
    required.update({PROPS + "chest_motion.scn", PROPS + "door_motion.scn",
                     SUV + "SUV.scn", SUV + "paint.res", SUV + "glass.res"})
    if set(record["outputs"]) != {"res://" + path for path in required}:
        raise ValueError("Incomplete world art manifest")
    for path in required:
        verify(path, record["outputs"]["res://" + path])
    print("PASS world art sources, notices, builder, native hinge timing and 12 runtime assets")


if __name__ == "__main__":
    check()
