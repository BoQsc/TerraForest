# SPDX-License-Identifier: 0BSD
"""Keep the Places integration family inside its independent storage reservation."""
from pathlib import Path
import re
from development_storage import ROOT, POLICY, _subtree
from retained_artifacts import ordinary_ancestors

M = 2**20
FIXTURE_LIMIT = 2304*M  # Historical input validation only.
REPORTS = ROOT / "reports/places_integration"
FIXTURES = ROOT / ".build/places_integration"
SCRIPT = "res://tests/places_integration.gd"
# Ordinary regression scripts share only the approved private profile and
# evidence lifecycle. Their other callers retain the default storage rules.
STARTUP_MODES = {"startup": [], "authoring": ["--generation-inputs-only"],
                 "renderprep": ["--render-preparation-only"]}
REGRESSION = {"townsigns": "town_signs", "coalmine": "coal_mine",
              **{name:"startup_resources" for name in STARTUP_MODES}}
STAMP = r"[0-9]{8}T[0-9]{12}Z"


def totals():
    sizes = []
    for path in (REPORTS, FIXTURES):
        ordinary_ancestors(path)
        sizes.append(_subtree(path, reject_links=True)[0] if path.exists() else 0)
    return sizes


def limits():
    # The private APPDATA tree is scratch. Its worlds also consume the
    # registered-world ceiling, including earlier profiles held for review.
    return dict(POLICY, owned_worlds=POLICY['owned_worlds']-profile_worlds())


def reservation(plan):
    """Include stop margins for in-flight writes, even for an in-memory check."""
    return dict(report_bytes=plan['report_bytes']+M, scratch_bytes=plan['scratch_bytes']+40*M,
                world_bytes=max(M, plan['world_bytes'])+24*M)


# Planned report, scratch and temporary-world space in MiB. Worlds are inside
# each isolated profile so charge them against both applicable ceilings.
HEADLESS = {"encounters": (1, 2, 0), "occupied": (1, 20, 0), "limits": (1, 2, 0), "inputio": (1, 4, 0), "prefetchio": (1, 2, 0), "textureio": (1, 2, 0), "startup": (1, 16, 0),
            "authoring": (1, 4, 0), "renderprep": (1, 4, 0), "townsigns": (1, 2, 0), "coalmine": (1, 4, 0), "probe": (1, 2, 0), "compat": (1, 4, 0), "plan": (1, 34, 0), "survey": (1, 1, 0), "contacts": (1, 2, 0), "rotations": (1, 2, 0),
            "validate": (1, 20, 0), "providers": (1, 2, 0), "catalogue": (1, 2, 0), "placement": (1, 3, 0), "fixtures": (1, 3, 0), "approach": (1, 3, 0), "scatter": (1, 3, 0),
            "generate": (2, 456, 112), "inspect": (1, 136, 32), "interact": (1, 152, 48), "damage": (1, 152, 48), "switch": (2, 136, 32)}
SPRINTS = {"sprint":"saved", "flats":"flats"}
RENDER = {"sprint": (3, 96, 0), "flats": (3, 96, 0), "create": (6, 520, 112), "recreate": (6, 196, 96), "resume": (6, 180, 32), "travel": (6, 128, 32), "replay": (6, 48, 0)}
PROFILES = FIXTURES / "profiles"


# Continued profiles have already published the same seed and cached the
# terrain. Keep the larger forecast on a cold, incomplete or unowned profile.
# The separate world charge and the live reserve still apply in both cases.
WARM_SCRATCH = {"inspect": 64, "switch": 64, "interact": 96, "damage": 96,
                "resume": 96, "travel": 96, "recreate": 160}


def warm_profile(profile):
    if profile.parent != PROFILES or not re.fullmatch(r"[a-f0-9]{32}", profile.name):
        return False
    owner = profile / "owner"
    ordinary_ancestors(owner)
    if not owner.is_file() or owner.read_text() != profile.name:
        return False
    root = profile / "Godot/app_userdata/TerraForest"
    archive = root / "worlds" / ("Places_" + profile.name[:16] + ".trw")
    cache = root / "terrain_cache"
    ordinary_ancestors(archive)
    ordinary_ancestors(cache)
    return (archive.is_file() and archive.stat().st_size > 0 and cache.is_dir()
            and _subtree(cache, reject_links=True)[0] >= 192*M)


def profile_worlds():
    count = 0
    ordinary_ancestors(PROFILES)
    for path in PROFILES.glob("*/Godot/app_userdata/TerraForest/worlds"):
        ordinary_ancestors(path)
        count += _subtree(path, reject_links=True)[0]
    return count


def claimed(command):
    return SCRIPT in command or any(str(v).startswith("--places-profile=") for v in command)


def sprint_flags(mode, slot):
    if mode not in SPRINTS:
        return []
    return ["--gameplay-source-slot="+slot, "--lab-seconds=30", "--lab-pacing=uncapped",
            "--lab-start="+SPRINTS[mode], "--lab-sprint-jump"] + (["--lab-building-front"] if mode=="flats" else [])


def request(command):
    if not claimed(command) or "--" not in command:
        return None
    engine = command[:command.index("--")]
    args = command[command.index("--")+1:]
    if (len(args)<8 or args[0] != "--temporary"
            or not re.fullmatch(r"--world-slot=check_[0-9a-f]{32}", args[1])
            or not args[3].startswith("--check-evidence-dir=")
            or not re.fullmatch(r"--places-mode=[a-z]+", args[4])
            or not re.fullmatch(r"--places-profile=[0-9a-f]{32}", args[5])
            or args[6:8] != ["--lab-exclusive-runtime", "--lab-runtime-watch"]):
        return None
    folder = Path(args[3].split("=", 1)[1])
    if folder.parent != REPORTS or not re.fullmatch(STAMP, folder.name):
        return None
    mode = args[4].split("=", 1)[1]
    test = REGRESSION.get(mode, "places_integration")
    if args[2] != "--derived-cache=user://" + test + "_" + args[1][-32:]:
        return None
    if mode in HEADLESS and args[8:] == STARTUP_MODES.get(mode, []):
        display = ["--headless"]
        plan = HEADLESS[mode]
    elif mode in RENDER:
        stem = "Places_"+args[5][-32:-16]
        wake_check = mode in ("create", "recreate", "resume") and args[8:] == ["--isolated-render", "--wakeup-test"]
        if not wake_check and not any(args[8:] == ["--isolated-render", *sprint_flags(mode,slot)]
                                      for slot in (stem, stem+"_2")):
            return None
        display = ["--fullscreen", "--resolution", "1920x1080"]
        plan = RENDER[mode]
    else:
        return None
    if engine[1:] != ["--path", str(ROOT), "--log-file", str(folder/"engine.log"),
                      *display, "--max-fps", "60", "--script", f"res://tests/{test}.gd"]:
        return None
    profile = PROFILES / args[5][-32:]
    scratch = WARM_SCRATCH[mode] if mode in WARM_SCRATCH and warm_profile(profile) else plan[1]
    return dict(report_bytes=plan[0]*M, scratch_bytes=scratch*M, world_bytes=plan[2]*M,
                profile=profile, report=folder)


def review_bytes(command):
    return (request(command) or {}).get("report_bytes", 0)


def environment(command, folder):
    import os
    item = request(command)
    if not item or Path(folder) != item["report"]:
        raise ValueError("Invalid Places check folder")
    profile = item["profile"]
    ordinary_ancestors(profile)
    if (profile / "owner").read_text() != profile.name:
        raise ValueError("Unowned Places profile")
    return dict(os.environ, APPDATA=str(profile))



class LiveBudget:
    """Track cumulative child writes. Re-measure real totals near a ceiling.

    The check loop polls at least every 200 ms between runner samples. Keep
    explicit headroom for archive publication or buffered writes in progress.
    No sampling or storage work runs on the game's render thread.
    """
    def __init__(self, gate):
        reports, fixtures = totals()
        self.report_limit = reports + gate["planned_report_bytes"]
        self.fixture_limit = fixtures + gate["planned_scratch_bytes"]
        room = gate["limits"]["owned_worlds"] - gate["bytes"]["owned_worlds"]
        self.world_room = profile_worlds() + min(room, gate["planned_world_bytes"])
        self.process = None
        self.reason = ""
        self.scans = 0
        self.writes = 0
        self.next_scan = 0
        self.last = {}
        self.refresh()

    def refresh(self):
        reports, fixtures = totals()
        worlds = profile_worlds()
        self.scans += 1
        self.last = dict(reports=reports, scratch=fixtures, worlds=worlds)
        room = dict(reports=self.report_limit-reports-M, scratch=self.fixture_limit-fixtures-40*M,
                    worlds=self.world_room-worlds-24*M)
        closest = min(room, key=room.get)
        if room[closest] <= 0:
            self.reason = f"Stopped before exhausting the Places {closest} reserve"
        self.next_scan = self.writes + max(0, min(64*M, room[closest]))

    def observe(self, handle):
        import ctypes
        from ctypes import wintypes
        self.process = handle
        self.io = (ctypes.c_ulonglong * 6)()
        self.reader = ctypes.WinDLL("kernel32", use_last_error=True).GetProcessIoCounters
        self.reader.argtypes = [wintypes.HANDLE, ctypes.c_void_p]
        self.reader.restype = wintypes.BOOL

    def stop(self):
        if not self.process or not self.reader(self.process, self.io):
            self.reason = "Cannot account for private child writes"
        else:
            self.writes = int(self.io[4])
            if self.writes >= self.next_scan:
                try:
                    self.refresh()
                except FileNotFoundError:
                    # An ordinary publication rename raced the scan. Count
                    # that output on the next poll and retain the prior bound.
                    self.next_scan = self.writes
                except OSError as error:
                    self.reason = str(error)
        return bool(self.reason)

    def report(self):
        return dict(reason=self.reason, child_write_bytes=self.writes, scans=self.scans,
                    last=self.last, world_limit=self.world_room)
