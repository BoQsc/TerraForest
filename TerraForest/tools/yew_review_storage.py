# SPDX-License-Identifier: 0BSD
"""Bound the 29 December grading review separately from other active checks."""
from pathlib import Path
import re
from development_storage import ROOT, LIMITS, _subtree, usage, current_session
from retained_artifacts import ordinary_ancestors

M = 2**20
# 128 MiB plus 48 MiB approved for a single populated crossing fixture.
FIXTURE_LIMIT = (128+48)*M
REPORTS = ROOT / "reports/yew_banks"
FIXTURES = ROOT / ".build/yew_banks"
SCRIPT = "res://tests/hollow_yew_banks.gd"
STAMP = r"[0-9]{8}T[0-9]{12}Z"
PLANS = {"places": M, "original": M, "grade": 2*M, "survey": M, "basecost": M, "bankcost": M, "expedition": 2*M,
         "fullbase": 2*M, "fullgrade": 2*M, "walk": M}
VIEWS = {"control": M, "before": 4*M, "after": 8*M, "measure": M, "oldroute": M, "newroute": M}


def totals():
    sizes = []
    for path in (REPORTS, FIXTURES):
        ordinary_ancestors(path)
        sizes.append(_subtree(path, reject_links=True)[0] if path.exists() else 0)
    return sizes


def limits():
    # Allow exactly this family's unused bytes. Always count prior failures.
    current = usage(ROOT, session=current_session())
    reports, scratch = totals()
    return dict(LIMITS, reports=current["reports"]-reports+48*M,
                scratch=current["scratch"]-scratch+FIXTURE_LIMIT,
                compiler_cache=4535549571+320*M, owned_worlds=57959237+256*M)


def review_bytes(command):
    if SCRIPT not in command or "--" not in command:
        return 0
    engine = command[:command.index("--")]
    args = command[command.index("--")+1:]
    if (len(args)<8 or args[0] != "--temporary" or not re.fullmatch(r"--world-slot=check_[0-9a-f]{32}", args[1])
            or not re.fullmatch(r"--derived-cache=user://hollow_yew_banks_[0-9a-f]{32}",args[2])
            or not args[3].startswith("--check-evidence-dir=") or args[4] != "--yew-readonly"):
        return 0
    folder = Path(args[3].split("=", 1)[1])
    if folder.parent != REPORTS or not re.fullmatch(STAMP,folder.name):
        return 0
    if not re.fullmatch(r"--banks=[a-z]+",args[5]):
        return 0
    mode = args[5][8:]
    # Admit only the protected runner's exact recipe. The log must stay
    # inside the same receipt and no extra launch options may escape it.
    presentation = ["--windowed","--resolution","1920x1080"] if mode in VIEWS else ["--headless"]
    recipe = ["--path",str(ROOT),"--log-file",str(folder/"engine.log"),
              *presentation,"--max-fps","60","--script",SCRIPT]
    if engine[1:] != recipe or args[6:8] != ["--lab-exclusive-runtime","--lab-runtime-watch"]:
        return 0
    if mode=="walk":
        if len(args)==9 and "--headless" in engine and re.fullmatch("--bank-world="+STAMP,args[8]):
            return PLANS[mode]
        return 0
    if mode in PLANS and len(args)==8 and "--headless" in engine:
        return PLANS[mode]
    if mode in VIEWS and "--headless" not in engine and "--windowed" in engine and args[-1]=="--isolated-render":
        if (len(args)==11 and mode in ("oldroute","newroute") and args[9]=="--bank-headroom"
                and re.fullmatch("--bank-world="+STAMP,args[8])):
            return VIEWS[mode]
        if (len(args)==11 and mode=="after" and re.fullmatch("--bank-world="+STAMP,args[8])
                and re.fullmatch(r"--bank-pairs=[a-z_]{1,40}(,[a-z_]{1,40}){0,2}",args[9])):
            labels = args[9].split("=",1)[1].split(",")
            if len(set(labels))!=len(labels):
                return 0
            return len(labels)*1054*1024+768*1024
        if len(args)==9 and mode in ("control","before"):
            return VIEWS[mode]
        if len(args)==10 and mode in VIEWS and re.fullmatch("--bank-world="+STAMP,args[8]):
            return VIEWS[mode]
    return 0
