# SPDX-License-Identifier: 0BSD
"""Admission limits for developer outputs, independent of gameplay budgets."""
import json
import os
from pathlib import Path
import stat
import sys
import re
from types import MappingProxyType
from cleanup_generation_copies import lease

from resource_limits import require_free_space
from retained_artifacts import ARCHIVE_BUDGET
from storage_scan_session import current_session

ROOT = Path(__file__).resolve().parents[1]
GIB = 1024**3
POLICY = MappingProxyType({'reports': 4*GIB, 'scratch': 2*GIB, 'archive': ARCHIVE_BUDGET,
                           'compiler_cache': 4*GIB, 'import_cache': 2*GIB, 'owned_worlds': 3*GIB})
# Compatibility for older launchers that build custom limits or mutate LIMITS.
# Their historical allowances cannot change the shared policy.
LIMITS = dict(POLICY)
POOL = ('reports', 'scratch', 'archive')
POOL_BYTES = sum(POLICY[k] for k in POOL)
TOTAL_BYTES = sum(POLICY.values())
TEMPORARY_BYTES = 2 * GIB
HIGH = 85
LOW = 75


def capacity(current, reserved=None):
    reserved = reserved or {}
    projected = {k: current[k] + reserved.get(k, 0) for k in POLICY}
    used = sum(projected[k] for k in POOL)
    return dict(pool_bytes=used, pool_limit=POOL_BYTES, pool_remaining=POOL_BYTES-used,
                total_bytes=sum(projected.values()), total_limit=TOTAL_BYTES,
                temporary_reserved=reserved.get('scratch', 0), temporary_limit=TEMPORARY_BYTES,
                maintenance_due=100*used >= HIGH*POOL_BYTES, target_bytes=LOW*POOL_BYTES//100)


class BudgetExceeded(OSError):
    """A forecast would cross a hard project limit."""

    def __init__(self, excess):
        self.excess = excess
        super().__init__('Development output budget reached. Run py -3 -B tools/storage_upkeep.py --apply '
                         'while idle, reuse existing outputs or narrow the check. ' + json.dumps(excess))


OWNED_SLOT = re.compile(r'(?:combined_stage_[0-9a-f]{32}|StartupBench_(?:FPS_[0-9T]+|[0-9a-f]{16,32})|(?:Metropolis|Island|Quests|Expedition|Parking|CoalMine|Reinforced|Exploration|HouseLights|SleeperHomes|Survival)_1703_[0-9a-f]{8}|(?:TraderRide|ClothingLoot|TraderClothes)_[0-9a-f]{12}|LauncherUI_1703_(?:Fixed|Final))\Z')


def register_worlds(command, folder, root=ROOT):
    """Budget accounting only; registry membership never grants deletion rights."""
    folder, root = Path(folder).absolute(), Path(root).absolute()
    if not folder.resolve().is_relative_to((root/'reports').resolve()):
        return
    slots = set()
    for value in command:
        for prefix in ('--trace-world-slot=','--benchmark-slot='):
            if value.startswith(prefix) and OWNED_SLOT.fullmatch(value[len(prefix):]):
                slots.add(value[len(prefix):])
    evidence_options = [c.split('=',1)[1] for c in command if c.startswith('--session-evidence-dir=')]
    evidence = Path(evidence_options[0]).absolute() if len(evidence_options)==1 else folder
    if (len(evidence_options)==1 and evidence.resolve().is_relative_to((root/'reports').resolve())
            and folder.resolve().is_relative_to(evidence.resolve())):
        for name in ('created_slot.json','world.json'):
            path = evidence/name
            if path.is_file():
                record = json.loads(path.read_text(encoding='utf-8'))
                value = record.get('slot', '')
                if OWNED_SLOT.fullmatch(value):
                    slots.add(value)
    if not slots:
        return
    registry = root/'reports/artifact_retention/owned_worlds.json'
    registry.parent.mkdir(parents=True, exist_ok=True)
    with lease(registry):
        previous = json.loads(registry.read_text()) if registry.exists() else {}
        for slot in slots:
            previous[slot] = {'last_report':str(folder.relative_to(root))}
        temporary = registry.with_suffix('.pending')
        temporary.write_text(json.dumps(previous,indent=2)); temporary.replace(registry)


def owned_world_bytes(root):
    registry = root/'reports/artifact_retention/owned_worlds.json'
    if not registry.exists():
        return 0
    slots = json.loads(registry.read_text())
    worlds = Path(os.environ['APPDATA'])/'Godot/app_userdata/TerraForest/worlds'
    total = 0
    if worlds.exists():
        info = worlds.lstat()
        if stat.S_ISLNK(info.st_mode) or getattr(info,'st_file_attributes',0)&0x400:
            raise OSError('Linked world root retained; inspect before capture')
    for slot in slots:
        if not OWNED_SLOT.fullmatch(slot):
            raise ValueError('Invalid test-world budget registry entry')
    # Slot identifiers contain no dot. One root scan finds exactly the same
    # slot.* members as the former per-slot glob, without reopening the whole
    # save directory for every registered test. Registry membership still grants
    # accounting only; saves and evidence are never changed here.
    if not worlds.exists():
        return 0
    owned = {os.path.normcase(slot) for slot in slots}
    for member in worlds.iterdir():
        prefix, separator, _ = member.name.partition('.')
        if not separator or os.path.normcase(prefix) not in owned:
            continue
        info = member.lstat()
        if stat.S_ISLNK(info.st_mode) or getattr(info,'st_file_attributes',0)&0x400:
            raise OSError('Linked test world retained; inspect before capture')
        if stat.S_ISDIR(info.st_mode):
            total += _subtree(member, reject_links=True)[0]
        elif stat.S_ISREG(info.st_mode):
            total += info.st_size
    return total


def _subtree(directory, *, reject_links=False):
    """Keep DirEntry metadata, including Windows reparse flags and lengths."""
    amount = work = 0
    pending = [directory]
    while pending:
        with os.scandir(pending.pop()) as entries:
            for entry in entries:
                work += 1
                info = entry.stat(follow_symlinks=False)
                if stat.S_ISLNK(info.st_mode) or getattr(info, 'st_file_attributes', 0) & 0x400:
                    if reject_links:
                        raise OSError('Linked test world retained; inspect before capture')
                    continue
                if stat.S_ISDIR(info.st_mode):
                    pending.append(entry.path)
                elif stat.S_ISREG(info.st_mode):
                    amount += info.st_size
    return amount, work


def usage(root, *, session=None):
    root = Path(root).absolute()
    if session:
        session.begin()
    total = dict.fromkeys(POLICY, 0)
    total['owned_worlds'] = owned_world_bytes(root)
    for name in ('reports', '.build', '.godot'):
        base = root/name
        if not base.exists():
            continue
        info = base.lstat()
        if stat.S_ISLNK(info.st_mode) or getattr(info,'st_file_attributes',0)&0x400:
            raise OSError('Development-output root is linked; inspect it before capture')
        # Always enumerate top-level members. Only large, unchanged subtrees
        # with live directory handles can be reused by an opted-in batch.
        default = {'reports': 'reports', '.godot': 'import_cache', '.build': 'scratch'}[name]
        with os.scandir(base) as entries:
            for entry in entries:
                info = entry.stat(follow_symlinks=False)
                if stat.S_ISLNK(info.st_mode) or getattr(info, 'st_file_attributes', 0) & 0x400:
                    continue
                if stat.S_ISREG(info.st_mode):
                    total[default] += info.st_size
                elif stat.S_ISDIR(info.st_mode):
                    category = default
                    if name == 'reports' and entry.name == 'retained_artifacts':
                        category = 'archive'
                    elif name == '.build' and entry.name in ('native', 'zig-local-cache', 'zig-global-cache'):
                        category = 'compiler_cache'
                    total[category] += (session.measure(Path(entry.path), _subtree) if session
                                        else _subtree(entry.path)[0])
    return total


def admit(root=ROOT, report_bytes=256*2**20, scratch_bytes=0, limits=None, world_bytes=128*2**20,
          *, archive_bytes=0, lifecycle=None, owner=None):
    """Read-only forecast, or hold the forecast through the supplied ExitStack."""
    from storage_operations import outstanding, reserve
    if lifecycle is not None:
        return lifecycle.enter_context(reserve(root, owner=owner, report_bytes=report_bytes,
            scratch_bytes=scratch_bytes, world_bytes=world_bytes, archive_bytes=archive_bytes,
            limits=limits)).receipt
    plan = dict(reports=report_bytes, scratch=scratch_bytes, owned_worlds=world_bytes, archive=archive_bytes)
    return forecast(root, plan, limits, outstanding(root)['reserved'])


def forecast(root, plan, limits, reserved):
    if any(type(n) is not int or n < 0 for n in plan.values()):
        raise ValueError('Planned output must be nonnegative integer bytes')
    local = limits or {}
    hard = {k: min(n, local.get(k, n)) for k, n in POLICY.items() if k not in ('reports', 'scratch')}
    # Smaller explicit limits remain restrictive. Old
    # "starting total + allowance" overrides cannot raise or partition the pool.
    for k in ('reports', 'scratch'):
        if k in local and local[k] < POLICY[k]:
            hard[k] = local[k]
    space = require_free_space(root, sum(plan.values()) + sum(reserved.values()))
    if space['status'] == 'warning':
        print(f"RESOURCE_BUDGET storage warning on {Path(root).absolute().anchor} "
              f"({space['available_bytes'] / GIB:.2f} GiB free, "
              f"{space['projected_free_bytes'] / GIB:.2f} GiB after planned work, "
              f"warning below {space['warning_bytes'] / GIB:.2f} GiB, "
              f"reserve {space['minimum_free_bytes'] / GIB:.2f} GiB). "
              "Run tools/storage_footprint.py to inspect usage.", file=sys.stderr, flush=True)
    current = usage(root, session=current_session())
    pending = {k: reserved.get(k, 0) + plan.get(k, 0) for k in POLICY}
    projected = capacity(current, pending)
    planned = {k: current[k] + pending[k] for k in POLICY}
    planned.update(pool=projected['pool_bytes'], total=projected['total_bytes'],
                   temporary=projected['temporary_reserved'])
    hard.update(pool=POOL_BYTES, total=TOTAL_BYTES, temporary=TEMPORARY_BYTES)
    excess = {k:dict(bytes=planned[k], limit=v) for k,v in hard.items() if planned[k] > v}
    if excess:
        raise BudgetExceeded(excess)
    return dict(bytes=current, limits={**POLICY, **hard}, free_space=space, capacity=projected,
                reserved_bytes=reserved, planned_report_bytes=plan['reports'],
                planned_scratch_bytes=plan['scratch'], planned_world_bytes=plan['owned_worlds'],
                planned_archive_bytes=plan['archive'])


if __name__ == '__main__':
    from storage_operations import outstanding
    current = usage(ROOT)
    active = outstanding(ROOT)
    print(json.dumps(dict(bytes=current, limits=LIMITS, capacity=capacity(current, active['reserved']),
                          operations=active), indent=2))
