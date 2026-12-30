# SPDX-License-Identifier: 0BSD
"""Scoped Alder Run studio receipts. No saved worlds or separate build."""
import re
from pathlib import Path
from development_storage import ROOT, LIMITS, _subtree, usage, current_session, admit
from retained_artifacts import ordinary_ancestors
from storage_scan_session import scan_session

SCRIPT = "res://tests/places_studio.gd"
REPORTS = ROOT / "reports/places_studio/alder_run"
MAX_BYTES = 12 * 2**20


def planned(command):
    if SCRIPT not in command or "--" not in command:
        return 0
    engine = command[:command.index("--")]
    args = command[len(engine)+1:]
    if (engine.count("--script") != 1 or engine[engine.index("--script")+1:] != [SCRIPT]
            or engine[1:3] != ["--path", str(ROOT)] or len(args) not in (5,6)
            or args[0] != "--temporary" or not re.fullmatch("--world-slot=check_[0-9a-f]{32}", args[1])
            or args[2] != "--derived-cache=user://places_studio_"+args[1][-32:]
            or not args[3].startswith("--check-evidence-dir=")):
        return 0
    folder = Path(args[3].split("=", 1)[1])
    if folder.parent != REPORTS or not re.fullmatch(r"\d{8}T\d{12}Z", folder.name):
        return 0
    if "--headless" in engine and len(args)==5 and args[4] in ("--bake", "--check", "--planting", "--planting-preview"):
        return 192 * 1024
    if "--windowed" in engine and args[4:] == ["--views","--isolated-render"]:
        return 3 * 2**20
    if ("--windowed" in engine and len(args)==6 and args[5]=="--isolated-render"
            and re.fullmatch(r"--view=[a-z][a-z0-9_]{0,39}", args[4])):
        return 640 * 1024
    return 0


def limits():
    ordinary_ancestors(REPORTS)
    total = _subtree(REPORTS, reject_links=True)[0] if REPORTS.exists() else 0
    current = usage(ROOT, session=current_session())
    return dict(LIMITS, reports=current["reports"]-total+MAX_BYTES, scratch=current["scratch"])


def reserve(command):
    size = planned(command)
    if not size:
        raise ValueError("Expected Alder Run studio --bake, --planting, --planting-preview, --check or isolated --views or --view=NAME")
    with scan_session():
        admit(ROOT, report_bytes=size, world_bytes=0, scratch_bytes=0, limits=limits())
