# SPDX-License-Identifier: 0BSD
"""Keep world admission independent of library visibility and art approval."""
import hashlib
import json
from pathlib import Path

# These headings correspond to the repository's world and performance checks.
# Evidence is reviewed by people. Checking paths cannot verify the conclusions.
CHECKS = ("world_quality", "generation", "interaction", "compatibility", "performance")


def fingerprint(spec, folder, outputs):
    """Cover actual runtime assets and generated bindings before activation."""
    sources = {}
    files = {path.name: data for path, data in outputs.items() if path.parent == folder}
    if "site.tres" not in files:
        files["building.tres"] = (folder / "building.tres").read_bytes()
    if spec.get("models"):
        files["props.res"] = (folder / "props.res").read_bytes()
    if spec.get("landscape"):
        if not spec["landscape"].get("native_only"):
            files["planting.res"] = (folder / "planting.res").read_bytes()
        if spec["landscape"]["finish"]:
            files["ground.gdshaderinc"] = (folder / "ground.gdshaderinc").read_bytes()
            if b"place_driveway(" in files["ground.gdshaderinc"]:
                files["runtime/driveway.gdshaderinc"] = (folder.parents[1] / "runtime/driveway.gdshaderinc").read_bytes()
            if b"place_verge(" in files["ground.gdshaderinc"]:
                files["runtime/roadside.gdshaderinc"] = (folder.parents[1] / "runtime/roadside.gdshaderinc").read_bytes()
    for name, data in files.items():
        if not name.endswith(".res"):
            data = data.replace(b"\r\n", b"\n")
        sources[name] = hashlib.sha256(data).hexdigest()
    return hashlib.sha256(json.dumps(sources, sort_keys=True).encode()).hexdigest()


def describe(spec, folder, outputs):
    return {"schema": 1, "id": spec["id"], "revision": spec["revision"],
            "sha256": fingerprint(spec, folder, outputs), "world_generation_enabled": False,
            "evidence": {check: "" for check in CHECKS}}


def approved(decision, candidate, root):
    if (set(decision) != set(candidate) or
            any(type(decision[key]) is not type(candidate[key]) or decision[key] != candidate[key]
                for key in ("schema", "id", "revision", "sha256"))):
        raise ValueError(f"{candidate['id']} approval does not match these exact runtime assets")
    if type(decision["world_generation_enabled"]) is not bool:
        raise ValueError("Invalid world decision")
    if not decision["world_generation_enabled"]:
        return False
    if not isinstance(decision["evidence"], dict) or set(decision["evidence"]) != set(CHECKS):
        raise ValueError("World decision is missing review categories")
    for category, name in decision["evidence"].items():
        if not isinstance(name, str) or not name or Path(name).is_absolute():
            raise ValueError(f"Missing admission evidence for {category}")
        target = (root / name).resolve()
        if (not target.is_relative_to(root) or target.relative_to(root).as_posix() != name
                or not target.is_file() or target.stat().st_size == 0):
            raise ValueError(f"Invalid admission evidence for {category}")
    return True


def apply(items, files, library, root):
    decisions = set()
    for spec, _, name in items:
        home = library / name
        path = home / "admission.json"
        if not path.exists():
            continue
        if path.resolve() != path:
            raise ValueError(f"Invalid approval path for {spec['id']}")
        decisions.add(path)
        if approved(json.loads(path.read_bytes()), describe(spec, home, files), root):
            site = home / "site.gd"
            files[site] = files[site].replace(b"const ENABLED = false", b"const ENABLED = true")
    if decisions != set(library.glob("*/*/admission.json")):
        raise ValueError("Unowned world admission")
