# SPDX-License-Identifier: 0BSD
"""List, search and check the repository deprecation register without starting Godot."""
import argparse
from datetime import date
import json
from pathlib import Path, PurePosixPath
import re
import subprocess
import sys


ROOT = Path(__file__).resolve().parents[2]
REGISTER = "TerraForest/docs/deprecations.json"
STATES = ("review", "deprecated", "retired")
TEXT = ("id", "status", "since", "title", "reason", "replacement", "remaining")
LISTS = ("paths", "evidence", "keys", "successors")


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT).decode("utf-8", "replace")


def validate(data, exists, previous=()):
    if not isinstance(data, dict) or data.get("schema") != 1:
        raise ValueError("expected schema 1")
    entries = data.get("entries")
    if not isinstance(entries, list) or not entries:
        raise ValueError("expected a non-empty entries array")
    ids = set()
    for i, entry in enumerate(entries):
        if not isinstance(entry, dict):
            raise ValueError(f"entry {i} must be an object")
        for field in TEXT:
            if not isinstance(entry.get(field), str) or not entry[field].strip():
                raise ValueError(f"entry {i} needs {field}")
        name = entry["id"]
        if name in ids or not re.fullmatch(r"[a-z][a-z0-9-]*", name):
            raise ValueError(f"duplicate or invalid id {name}")
        ids.add(name)
        if entry["status"] not in STATES:
            raise ValueError(f"{name} has unknown status")
        if date.fromisoformat(entry["since"]).isoformat() != entry["since"]:
            raise ValueError(f"{name} needs YYYY-MM-DD")
        for field in LISTS:
            values = entry.get(field, [])
            if (not isinstance(values, list) or
                    any(not isinstance(s, str) or not s.strip() for s in values) or
                    len(set(values)) != len(values) or
                    (field in ("paths", "evidence") and not values)):
                raise ValueError(f"{name} has invalid {field}")
            if field == "keys":
                continue
            for path in values:
                parts = PurePosixPath(path)
                if (parts.is_absolute() or ".." in parts.parts or ":" in path or
                        "\\" in path or str(parts) != path or not parts.name):
                    raise ValueError(f"{name} needs a repository-relative file: {path}")
                if field == "paths" and entry["status"] == "retired":
                    continue
                if not exists(path):
                    raise ValueError(f"{name} missing {field} file: {path}")
    lost = set(previous) - ids
    if lost:
        raise ValueError(f"keep stable IDs, mark completed migrations retired: {sorted(lost)}")
    return entries


def search(entries, query):
    term = query.replace("\\", "/").casefold().removeprefix("res://").removeprefix("./")
    term = term.removesuffix(".import").removesuffix(".uid")
    for entry in entries:
        values = [entry[k] for k in ("id", "title", "replacement")]
        for field in ("paths", "keys", "successors"):
            values.extend(entry.get(field, []))
        if any(term in value.casefold() for value in values):
            yield entry


def added_references(entries, diff):
    # Only flag literal references to art or code. Persisted keys remain usable.
    targets = {}
    for entry in entries:
        if entry["status"] == "review":
            continue
        for path in entry["paths"]:
            literal = path.removeprefix("TerraForest/").casefold()
            targets.setdefault(literal, set()).add(entry["id"])
    hits = {}
    source = ""
    for line in diff.splitlines():
        if line.startswith("+++ b/"):
            source = line[6:]
        elif line.startswith("+"):
            line = line.casefold().replace("\\", "/")
            for literal, names in targets.items():
                if literal in line:
                    for name in names:
                        hits.setdefault(name, set()).add(source)
    return hits


def staged():
    files = set(git("ls-files", "-z").split("\0"))
    old = ()
    if git("ls-tree", "--name-only", "HEAD", "--", REGISTER).strip():
        old = [e["id"] for e in json.loads(git("show", "HEAD:" + REGISTER))["entries"]]
    if REGISTER not in files:
        raise ValueError("missing staged register")
    entries = validate(json.loads(git("show", ":" + REGISTER)), files.__contains__, old)
    diff = git("diff", "--cached", "--no-ext-diff", "--no-textconv", "--no-color",
               "--dst-prefix=b/", "--diff-filter=ACMR", "-U0", "--",
               "*.gd", "*.gdshader", "*.tscn", "*.tres", "*.cpp", "*.hpp", "*.py",
               "*.json", ":(exclude)" + REGISTER)
    for name, sources in sorted(added_references(entries, diff).items()):
        print(f"Review {name} in {', '.join(sorted(sources))}. "
              f"Run py -3 -B TerraForest/tools/deprecations.py {name}", file=sys.stderr)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("query", nargs="?", help="ID, name, key, successor or asset path")
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--check", action="store_true", help="validate working files")
    modes.add_argument("--staged", action="store_true", help="validate the commit index")
    args = parser.parse_args()
    try:
        if args.staged:
            staged()
            return 0
        data = json.loads((ROOT / REGISTER).read_text(encoding="utf-8"))
        entries = validate(data, lambda p: (ROOT / p).is_file())
        if args.check:
            print(f"Verified {len(entries)} deprecation records")
            return 0
        matches = list(search(entries, args.query or ""))
        if not matches:
            print("No matching record.")
            return 1
        for entry in matches:
            print(f"{entry['id']}  [{entry['status']}]  {entry['title']} -> {entry['replacement']}")
            if args.query:
                print(f"  {entry['since']}  {entry['reason']}\n  {entry['remaining']}")
                for field in LISTS:
                    for value in entry.get(field, []):
                        print(f"  {field}  {value}")
        return 0
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        print(f"{REGISTER}: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
