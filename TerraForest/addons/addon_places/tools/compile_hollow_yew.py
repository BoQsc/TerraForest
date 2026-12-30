# SPDX-License-Identifier: 0BSD
"""Compatibility entry for existing review commands. Use author.py for new work."""
import hashlib
import json
import sys
import recipes

SITE = recipes.LIB / "next/hollow_yew"


def compile_site():
    spec = json.loads((SITE / "world.json").read_bytes())
    original = recipes.compact(json.loads((SITE / "place.json").read_bytes()), spec["terrain"])
    return recipes.door_pairs.compile_pairs(original, spec)


if __name__ == "__main__":
    if sys.argv[1:] == ["--write"]:
        import check
        check.catalogue(build=True)
    data = compile_site()
    if (SITE / "site.tres").read_bytes().replace(b"\r\n", b"\n") != data:
        sys.exit("Stale Hollow Yew site")
    print("Hollow Yew compact prefab", hashlib.sha256(data).hexdigest())
