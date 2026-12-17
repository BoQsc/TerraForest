# SPDX-License-Identifier: 0BSD
"""Verify M2.5 appointments and solver decisions without launching the game."""
import argparse
import base64
import hashlib
import json
import re
import sys

import analyze_resident_recovery as old
from analyze_resident_recovery import BASE, ENTRY, WORDS, payload, require, load_manifest

SWITCH = '--tf-resident-authority'
SCENES = ('resident_recovery', 'resident_authority')
CASES = ('full', 'paused', 'hand', 'head', 'early', 'late', 'retry')
PAUSES = [4, 5, 26, 74, 75]
MASKS = {'hand': 16, 'head': 2}


def appointment(mask):
    """Independently count the proxy work from the authored save layout."""
    require(isinstance(mask, int) and 0 <= mask < 1 << 14, 'Unknown missing part')
    # The pelvis and torso always remain. Save mask bits 4 and 7 denote hands.
    surviving = [bit for bit in range(1, 14) if not mask & (1 << bit)]
    simple = sum(i not in (1, 4, 7) for i in surviving)
    hands = sum(i in (4, 7) for i in surviving)
    return 24 + 1 + 2 + simple + 16 * hands + 3 * int(1 in surviving) + 1


def expected_jobs(mask):
    stages = list(range(6)) + [6] * 17 + [7]
    result = [f'configure_{i}' for i in stages] + ['pose', 'install', 'install']
    for bit in range(1, 14):
        if mask & (1 << bit):
            continue
        if bit == 1:
            result.extend(['sample', 'clean'])
        result.extend(['hand'] * 16 if bit in (4, 7) else ['install'])
    result.append('publish')
    return result


def selection(points, resting=False, player_speed=0.0):
    """Independent reducer for the arena floor, stationary player and own rig.

    Each item is (bone index, full contact bytes, terrain key). The player
    in the controlled scene is stationary. Unidentified external dynamic
    bodies cannot be inferred from contact bytes and must fail this check.
    """
    eligible = []
    moving = loaded = False
    for bone, raw, patch in points:
        peer, _, _, *v = ENTRY.unpack(raw)
        require(peer >= -2, 'Unknown peer')
        normal_y = v[4]
        load = peer == -2 and normal_y < -.25 and abs(player_speed) < 1.
        loaded |= load
        moving |= peer < 0 and not load and sum(x*x for x in v[12:15]) > .1**2
        if peer < 0 and not resting and normal_y >= .2:
            eligible.append((v[7], bone, WORDS.unpack(raw), patch))
    result = dict(valid=len(points), candidates=len(eligible), bone=-1, moving=moving, load=loaded)
    if eligible:
        _, bone, words, patch = min(eligible)
        result.update(bone=bone, key=base64.b64encode(WORDS.pack(*words)).decode(), patch=list(patch))
    return result


def review_ticks(first, live):
    # The controller accumulates the fixed delta and reviews at 0.1 s.
    # A second actor still calls the island solver during the live pause.
    # After restoring there is only one actor so the accumulator is retained.
    elapsed = 0.
    held = 18 if live else 3
    for i in range(1 if live else 0, 48 if live else 12):
        if held <= i < held+3:
            if live:
                elapsed = 0.
            continue
        elapsed += 1./60.
        if elapsed >= .1:
            elapsed = 0.
            yield first+i-1


def verify_reviews(sample):
    """Use unsorted direct observations of the previous eligible solve."""
    _, p, observed = sample
    witnessed = p['selection']
    stats = p['audit']
    if not p['authorized']:
        require(witnessed == [[], []] and stats['reviews'] == 0, 'Control executed candidate')
        return
    total = entries = supports = 0
    for live, frames, raw, reviews in zip((True, False), p['frames'], observed, witnessed, strict=True):
        first = frames[0][0]
        require([r['tick'] for r in reviews] == list(review_ticks(first, live)), 'Wrong review cadence')
        for r in reviews:
            i = r['tick'] - first
            require(0 <= i < len(frames)-1 and not frames[i][1] and not frames[i+1][1]
                    and frames[i][0] == r['tick'] and not r['resting'], 'Stale or suspended input')
            items = [(b, pt, (0,0,0)) for b, row in raw[i].items() for pt in row]
            choice = selection(items)
            require(choice == selection(items[::-1]) and choice == selection(items[1:] + items[:1]),
                    'Order-dependent reference')
            require(r == dict(choice, tick=first+i, resting=False), 'Incorrect gameplay decision')
            total += 1
            entries += len(items)
            supports += choice['candidates']
    require(total == stats['reviews'] and entries == stats['review_entries']
            and supports == stats['supports'] and stats['equal_height'] > 0, 'Incomplete support record')


def check_lease(lease, due, pauses=0, early=False, late=False, *, holds=None):
    expected_holds = int(early) if holds is None else holds
    require(lease['due'] == lease['grants'] == due and lease['request_tick'] >= 0
            and lease['last_frame'] - lease['request_tick'] == due+pauses
            and lease['held'] == expected_holds and lease['phase'] == (5 if late else 4)
            and lease['reason'] == ('missed appointment' if late else '')
            and lease['last'] == ('miss' if late else 'publish'), 'Appointment changed')
    require(lease['peak_draw_us'] >= lease['peak_us'] > 0 and
            0 <= lease['overruns'] <= due and 0 <= lease['draw_overruns'] <= due,
            'Invalid cost accounting')


def check_case(case, rate, enabled, *, job_plan=None):
    label = case['label']
    mask = MASKS.get(label, 0)
    due = appointment(mask)
    pauses = PAUSES if label == 'paused' else []
    require(case['mask'] == mask and case['pause'] == pauses, 'Wrong anatomy or pauses')
    service = case['service']
    require(service[0][:3] == [0,0,1] and 1 < len(service) <= 200, 'Missing admission')
    ticks, previous = [], -1
    for i, (step, draw, available, usec) in enumerate(service):
        require(step == i and available == int(i not in pauses) and usec >= 0, 'Invalid service')
        # A pair may start on either the first or the second physics callback.
        if rate == 30:
            require(draw in (i//2, (i+1)//2), 'Wrong catch-up cadence')
            if i >= 2:
                require(draw == 1 + service[i-2][1], 'Missing second tick')
        else:
            require(draw == i * (rate//60), 'Wrong presentation cadence')
        if i and available and (enabled or draw != previous):
            ticks.append(i)
            previous = draw
    require(len(ticks) == due and len(service) == ticks[-1]+1, 'Wrong service count or end')
    jobs = expected_jobs(mask)
    require(len(jobs) == due, 'Anatomy work differs')
    if job_plan is not None:
        require(enabled, 'Different job plan on legacy control')
        jobs = job_plan(mask, label, case['extra'])
    elif label == 'early':
        require(case['extra'] == 'install', 'Missing early work')
        del jobs[26]
        jobs.insert(-1, 'hold')
    elif label == 'late':
        require(case['extra'] == 'repeat pelvis', 'Missing extra work')
        jobs.insert(26, 'install')
        jobs = jobs[:due-1] + ['miss']
    else:
        require(not case['extra'], 'Unexpected work')
    require(case['units'] == [[t,j,name] for j,(t,name) in enumerate(zip(ticks,jobs,strict=True),1)],
            'Double grant, missing job or changed shape order')
    lease = case['lease']
    if enabled:
        check_lease(lease, due, len(pauses), label == 'early', label == 'late',
                    holds=jobs.count('hold') if job_plan is not None else None)
        require(lease['max_grants_in_draw'] == (2 if rate == 30 else 1), 'Incorrect draw accounting')
    else:
        require(lease['due'] == 0 and lease['grants'] == 73 and lease['reason'] == ''
                and lease['last'] == 'publish', 'Frame control changed')
    if label == 'late':
        require(case['published'] == -1 and not case['states'] and not case['contacts']
                and not case['handoff'], 'Invalid late delivery')
    else:
        require(case['published'] == ticks[-1] and len(case['states']) == len(case['contacts']) == 16
                and all(re.fullmatch('[a-f0-9]{64}', code)
                        for code in [case['handoff'], *case['states'], *case['contacts']]),
                'Wrong publication or incomplete downstream evidence')


def check_schedule(data, rate, enabled, primed, *, job_plan=None):
    require(data['authorized'] == enabled and data['primed'] == primed, 'Wrong schedule mode')
    cases = data['cases']
    require(tuple(c['label'] for c in cases) == (CASES if enabled else ('full',)), 'Incomplete cases')
    owner, rig = data['owner'], data['audit']
    published = 6 if enabled else 1
    require(not owner['fault'] and not owner['active'] and not owner['open'] and
            owner['released'] == owner['admitted'] == len(cases) + 2 * primed and
            owner['restored'] == rig['attached'] == rig['retired'] == published and
            owner['canceled'] == int(enabled) and rig['frames'] == 16*published and
            rig['incomplete'] == rig['ambiguous'] == rig['clipped'] == rig['exhausted'] == 0,
            'Invalid lifetime or incomplete record')
    seen = set()
    for c in cases:
        check_case(c, rate, enabled, job_plan=job_plan)
        token = c['lease']['generation']
        require(token > 0 and token not in seen, 'Reused generation')
        seen.add(token)
        if c['label'] in ('paused','retry','early'):
            require(c['handoff'] == cases[0]['handoff'], 'Early completion or pauses changed geometry')


def verify_fixed(sample, enabled):
    original, p, _ = sample
    require(p['authorized'] == enabled and original['restore']['published'] == 2 + appointment(0)
            and [entry[2] for entry in p['grants']] == expected_jobs(0),
            'Wrong service order or timing')
    require(len(base64.b64decode(p['fixture'], validate=True)) == 1328, 'Wrong native save size')
    if enabled:
        check_lease(p['appointment'], appointment(0))
    verify_reviews(sample)


# Ordered processes in the bounded run. Rates group 60 Hz simulation
# callbacks differently. They do not measure throughput.
FIXED = ('B', 'B', 'D', 'D')
GROUPS = (('B', 30, False),) * 2 + (('B', 30, True),) * 2 + tuple(
    ('D', rate, primed) for primed in (False, True) for rate in (30, 60, 120))
SOURCE = '5aebded754ee3e9237f63a623caa885e751e595459856dded92444c09fb2325e'
HANDOFF = '3270fd29de6b89d5940e522eb4f747404a56a73124f325167d0c888df7c8df6b'


def archive(stage):
    require(stage in ('reference', 'schedule', 'guard', 'owner'), 'Wrong archive')
    name = f'resident-authority-{stage}-20261217.archive.json'
    record = load_manifest(BASE.parent/'retained_artifacts'/name)
    info = record['provenance']
    require(info['owner'] == 'resident-authority' and info['scored'] is False
            and info['base'] == 'cf161312', 'Wrong evidence owner')
    members = {r['path']:r['sha256'] for r in record['files']}
    captures = info['captures']
    require(captures and len(set(v[0] for v in captures)) == len(captures), 'Duplicate capture')
    for stamp, sha, _ in captures:
        require(members.get(f'reports/checks/{stamp}/run.json') == sha, 'Unknown receipt')
    return captures, members


def qualify(stamp, run, mode, previous, rate=60, fixture=None, primed=False, route=None, forest=False):
    scene = 'resident_authority_forest' if forest else SCENES[int(fixture is not None)]
    cmd, result, pin = run['command'], run['result'], run['fixed_inputs']
    require(run['mode'] == mode and run['utc'] == stamp and run['scope'] == scene
            and run['previous'] == previous and run['verified_after'] and result['passed']
            and not result['diagnostics'] and result['exit_code'] == 0
            and result['private_desktop'] and result['runtime_slot']['qualified'], 'Unqualified process')
    power = result['process_observer']
    require(power['passed'] and len(power['rows']) >= 2 and
            all(r[1:3] == [1, old.QUIET] for r in power['rows']), 'Different power conditions')
    token = re.fullmatch(r'--world-slot=check_([0-9a-f]{32})', cmd[12])
    flags = old.FIXED + [old.FLAGS['B']]
    if forest:
        flags = [*old.FIXED[:2], '--forest', '--gameplay-construction', '--no-zombies',
                 '--tf-world-residents', '--tf-collision-readiness', old.FLAGS['B'], '--authority-forest']
    if mode == 'D':
        flags.append(SWITCH)
    if route:
        flags.append('--authority-route')
        if route == 'delay':
            flags.append('--authority-delay-edge')
    if primed:
        flags.append('--authority-primed')
    if fixture is not None:
        flags.append('--authority-input=' + fixture)
    require(cmd[1:5] == ['--path',str(BASE.parents[1]),'--log-file',str(BASE/stamp/'engine.log')]
            and cmd[5:12] == ['--headless','--fixed-fps',str(rate),'--script',
                               'res://tests/'+scene+'.gd','--','--temporary']
            and token and cmd[13] == '--derived-cache=user://' + scene + '_' + token[1]
            and cmd[14] == '--check-evidence-dir=' + str(BASE/stamp)
            and cmd[15:] == flags, 'Unrecognized workload')
    require(result['launch_inputs']['sha256'] == hashlib.sha256(json.dumps(pin,sort_keys=True).encode()).hexdigest()
            and run['engine_sha256'] == pin['engine']
            and run['test_sha256'] == pin['resident']['tests/'+scene+'.gd'], 'Input drift')
    return cmd[0], pin


def fixed_sample(console, enabled):
    require('RESIDENT_RECOVERY passed=true' in console, 'Failed check')
    a, p = payload(console, 'RESIDENT_RESULT '), payload(console, 'RECOVERY_RESULT ')
    sample = a, p, old.validate_work(a, p, 'B')
    verify_fixed(sample, enabled)
    require(a['restore']['save'] == SOURCE and a['restore']['handoff'] == HANDOFF,
            'Changed save or geometry')
    require([len(v) for v in p['rest_us']] == [48, 12] and
            all(min(v) >= 0 and sum(v) > 0 for v in p['rest_us']), 'Missing direct timers')
    return sample


def compare_fixed(reference, sample, previous_format=False):
    diff = old.differences(reference, sample)
    fields = ('native_rows',) if previous_format else ('fixture','details','native_rows')
    require(not diff['other_changes'] and diff['phases_match'] and diff['delivery_matches']
            and diff['grants_match'] and diff['matching_packets']
            and all(not diff[k]['lost'] and not diff[k]['added'] for k in ('live', 'restored'))
            and all(reference[1][k] == sample[1][k] for k in fields),
            'Unapproved change to movement, handoff, work or ordered results')
    return [diff[k]['reordered'] for k in ('live', 'restored')]


def compare_schedule(reference, sample, full_only):
    # Compare corresponding registrations across processes. Distinct
    # generations within the same process have distinct physics history.
    fields = ['handoff', 'states', 'contacts']
    if not full_only:
        fields.extend(['published', 'units', 'pause', 'mask', 'label'])
    count = 1 if full_only else len(CASES)
    require(all(a[key] == b[key] for a, b in zip(reference['cases'][:count], sample['cases'][:count],
                                                  strict=True) for key in fields),
            'Changed handoff, downstream state, contact or appointment across presentations')


def analyze(entries, route=None):
    require(len(entries) == len(FIXED)+len(GROUPS), 'Incomplete series')
    previous, full, grouping, references = [], [], [], {}
    pin = fixture = None
    for i, entry in enumerate(entries):
        stamp, run, log = old.checked_capture(entry)
        console = log.decode('utf-8-sig')
        if i < len(FIXED):
            mode = FIXED[i]
            key = qualify(stamp, run, mode, previous, route=route)
            sample = fixed_sample(console, mode == 'D')
            if not full:
                fixture = sample[1]['fixture']
                pin = key
            compare_fixed(full[0] if full else sample, sample)
            full.append(sample)
        else:
            mode, rate, primed = GROUPS[i-len(FIXED)]
            key = qualify(stamp, run, mode, previous, rate, fixture, primed)
            require('AUTHORITY_SCHEDULE passed=true' in console, 'Failed schedule')
            data = payload(console, 'AUTHORITY_RESULT ')
            check_schedule(data, rate, mode == 'D', primed)
            require(data['save'] == SOURCE, 'Wrong schedule input')
            if primed:
                require(data['cases'][0]['handoff'] == HANDOFF, 'Cache input did not reproduce the live handoff')
            control = references.setdefault(('B', primed), data)
            compare_schedule(control, data, True)
            if mode == 'D':
                compare_schedule(references.setdefault(('D', primed), data), data, False)
            grouping.append(data)
        require(key == pin, 'Input drift between processes')
        previous.append(stamp)
    require(full[2][1]['selection'] == full[3][1]['selection'], 'Changed gameplay selection')
    return full, grouping


def check_guard(p):
    data = p['guard']
    if not p['authorized']:
        require(data == {}, 'Guard intervention affected control')
        return
    ticks, owner = data['ticks'], data['owner']
    require(len(ticks) == 3 and ticks[0] > 0 and ticks == list(range(ticks[0], ticks[0]+3))
            and data['invalid'] == data['incomplete'] == 1 and data['unpublished_points'] == 0
            and not owner['active'] and not owner['fault'] and not owner['open']
            and owner['admitted'] == owner['released'] == 9, 'Interrupted solve leaked or stopped the world')


def route_packet(sample, delayed=False):
    """Use all 29 validated half-metre segments. No change to native planning."""
    p = sample[1]
    require(p['delayed_route'] == delayed and len(p['route_fields']) == 6 and
            all(len(fields) == 9 for fields in p['route_fields']), 'Missing first navigation fields')
    prefix = [12,12,4,1] if delayed else [12,12,5,0]
    require(p['route_work'] == prefix + [0]*157, 'Nonrepeatable route work')
    check_guard(p)


def compare_interruption(reference, standard, delayed):
    """Keep the original mismatch. Verify what one late edge can reproduce."""
    def changes(before, after):
        return [i for i,(l,r) in enumerate(zip(before, after, strict=True)) if l != r]

    diff = old.differences(reference, standard)
    require(diff['other_changes'] == ['other'] and diff['matching_packets']
            and diff['delivery_matches'] and diff['grants_match'], 'Changed historical divergence')
    before, after = standard[1]['route_fields'], delayed[1]['route_fields']
    require(before[:2] == after[:2] and 5 in changes(before[2], after[2]),
            'First changed navigation target missing')
    compare_fixed(reference, delayed)
    return changes([row[1] for row in reference[0]['states']], [row[1] for row in standard[0]['states']])


def check_controls(reference, standard, delayed):
    """The unmodified pair already exhibits both secondary routes."""
    before, initial = old.reading(reference[0], [], 'B')
    after, next_run = old.reading(reference[1], [], 'B')
    require(before == after, 'Pre-change drift')
    compare_fixed(initial, standard, previous_format=True)
    compare_fixed(next_run, delayed, previous_format=True)

    # The first implementation let a skipped wake observation change the
    # rest review clock. Preserve that failure and its first visible effect.
    _, run, log = old.checked_capture(reference[2])
    require(run['mode'] == 'D' and run['verified_after'] and not run['result']['passed']
            and b'scheduled release and solver ledger' in log, 'Missing wake clock failure')
    failed = payload(log.decode('utf-8-sig'), 'RESIDENT_RESULT ')
    changed = [i for i,(l,r) in enumerate(zip(failed['restore']['states'],
                                               initial[0]['restore']['states'], strict=True)) if l[0]!=r[0]]
    require(changed == [9,10,11], 'Different first wake divergence')
    stamp, run, log = old.checked_capture(reference[3])
    qualify(stamp, run, 'D', [])
    console = log.decode('utf-8-sig')
    a, p = payload(console, 'RESIDENT_RESULT '), payload(console, 'RECOVERY_RESULT ')
    corrected = a, p, old.validate_work(a,p,'B')
    verify_fixed(corrected, True)
    compare_fixed(initial, corrected, previous_format=True)


def check_routes(entries, guard, full, pin, reference):
    previous, short = [], []
    for mode, entry in zip(('B','D'), entries, strict=True):
        stamp, run, log = old.checked_capture(entry)
        _, inputs = qualify(stamp, run, mode, previous, route='delay')
        require(inputs == pin, 'Different delayed-route inputs')
        v = fixed_sample(log.decode('utf-8-sig'), mode == 'D')
        route_packet(v, delayed=True)
        short.append(v)
        previous.append(stamp)
    compare_fixed(short[0], short[1])
    require(short[0][1]['route_fields'] == short[1][1]['route_fields'], 'Changed early navigation')
    for sample in full:
        route_packet(sample)
        require(sample[1]['route_fields'] == full[0][1]['route_fields'], 'Changed initial targets')
    recovered = []
    for i, entry in enumerate(guard[:4]):
        stamp, run, log = old.checked_capture(entry)
        qualify(stamp, run, FIXED[i], [r[0] for r in guard[:i]])
        sample = fixed_sample(log.decode('utf-8-sig'), FIXED[i] == 'D')
        check_guard(sample[1])
        if i == 2:
            recovered = compare_interruption(sample, full[0], short[0])
        else:
            compare_fixed(sample, full[0])
    check_controls(reference, full[0], short[0])
    require(recovered == list(range(2,160)), 'Missing headless route difference')
    return recovered


def validate_regression(entry, matched):
    stamp, run, log = old.checked_capture(entry)
    result = run['result']
    require(run['mode'] == 'D' and run['scope'] == SCENES[0] and run['verified_after']
            and run['command'][-1] == SWITCH and result['private_desktop'] and result['exit_code'] == 1
            and result['process_observer']['passed'] and not result['passed']
            and b'guard stopped world' in log and b'Resident world rejected process boundary' in log,
            'Missing interrupted report reproduction')
    original = run['fixed_inputs']
    def changed(before, after):
        return {k for k in before.keys() | after.keys() if before.get(k) != after.get(k)}

    require(changed(original, matched) == {'binding', 'resident'}
            and changed(original['resident'], matched['resident']) ==
            {'addons/characters/runtime/resident_world_binding.hpp'}
            and changed(original['binding']['inputs'], matched['binding']['inputs']) ==
            {'resident_world_binding.hpp', 'resident_recovery.hpp'}
            and original['binding']['key'] != matched['binding']['key'],
            'Unmatched interrupted report challenge')
    return stamp


def check_streamed(entry, members, original=True):
    stamp, run, log = old.checked_capture(entry)
    cmd, result = run['command'], run['result']
    require(cmd[5:12] == ['--headless','--max-fps','60','--script',
                          'res://tests/zombie_ragdoll_reactivation.gd','--','--temporary']
            and cmd[14:] == ['--check-evidence-dir=' + str(BASE/stamp), *old.FIXED[:2], '--forest',
                             '--gameplay-construction','--no-zombies','--tf-world-residents',
                             '--tf-collision-readiness', old.FLAGS['B'], SWITCH]
            and run['test_sha256'] == members['tests/zombie_ragdoll_reactivation.gd']
            and result['passed'] and result['exit_code'] == 0 and result['private_desktop']
            and result['runtime_slot']['qualified'], 'Wrong forest check')
    phases, pushes, v = world_result(log.decode('utf-8-sig'), True)
    reference = old.read_world('owner',6,'B',True)
    if original:
        require(phases == reference['phases'] and pushes == reference['pushes'] and
                all(v['contacts'][k] == reference['witness']['contacts'][k] for k in
                    ('maximum','packet_peak','packet_capacity','seams','patch_a','patch_b','report_slots')),
                'Changed initial streamed observation')
    else:
        require(not any(l == r for l,r in zip(phases,reference['phases'],strict=True))
                and pushes == [15,124,228], 'Lost the unmatched free-running observation')
    return v


def world_result(console, enabled, *, holds=0):
    phases = [json.loads(row.split(' ',1)[1]) for row in console.splitlines() if row.startswith('REACTIVATION ')]
    pushes = [int(row.split()[1]) for row in console.splitlines() if row.startswith('PUSH_CONTACTS ')]
    require(len(phases) == 15 and len(pushes) == 3 and min(pushes) > 0
            and all(p['finite'] and p['joints_intact'] and p['anchor_error'] < .08
                    and p['linear'] < 12 and p['angular'] < 120 and p['radius'] < 2.5
                    and p['final']['joints'] == 14 for p in phases) and phases[-1]['final']['sleeping'] == 15
            and '[TerrainRewrite] Temporary test world: save skipped' in console
            and 'ZOMBIE_RAGDOLL_REACTIVATION failures=0' in console, 'Changed interaction, save or rest')
    v = payload(console, 'RESIDENT_RECOVERY_WORLD ')
    owner, rig = v['ledger'], v['contacts']
    if enabled:
        check_lease(v['lease'], 73, holds=holds)
        require(rig['reviews'] > 0 and rig['supports'] > 0 and rig['impact_entries'] > 0
                and rig['impact_members'] > 0 and rig['load_members'] > 0, 'No solver activity')
    else:
        require(v['lease']['due'] == 0 and v['lease']['grants'] == 73 and rig['reviews'] == 0,
                'Wrong forest control')
    require(v['published'] == 73 and v['source_bytes'] == 1328 and not owner['fault'] and not owner['open']
            and not owner['active'] and owner['admitted'] == owner['released'] == rig['attached'] == rig['retired'] == 2
            and owner['restored'] == 1 and rig['frozen'] == rig['resumed'] == 3
            and rig['clipped'] == rig['exhausted'] == rig['incomplete'] == rig['ambiguous'] == 0,
            'World coverage lost')
    return phases, pushes, v


def forest_signature(raw):
    """Two SHA-256 digests per callback, including the twelve paused ticks."""
    keys = raw['inputs']
    require(set(keys) == {'pose','death','player','home'}
            and all(re.fullmatch('[a-f0-9]{64}', keys[k]) for k in ('pose','death'))
            and len(base64.b64decode(keys['player'], validate=True)) == 52
            and len(base64.b64decode(keys['home'], validate=True)) == 16, 'Missing initial streamed state')
    evidence = base64.b64decode(raw['hashes'], validate=True)
    require(raw['frames'] == 4650 and raw['paused'] == 12 and len(evidence) == 64*raw['frames'],
            'Incomplete streamed comparison')
    return keys, evidence


def verify_forest(entries, pin):
    previous, results = [], []
    reference = old.read_world('owner',6,'B',True)
    fields = ('frames','paused','points','maximum','packet_peak','packet_capacity',
              'report_slots','seams','patch_a','patch_b','removed','high')
    stable = decisions = None
    for mode, entry in zip(FIXED, entries, strict=True):
        stamp, run, log = old.checked_capture(entry)
        _, inputs = qualify(stamp, run, mode, previous, forest=True)
        require(inputs == pin, 'Different forest inputs')
        console = log.decode('utf-8-sig')
        phases, pushes, world = world_result(console, mode == 'D')
        rig = world['contacts']
        signature = forest_signature(payload(console, 'FOREST_STREAM '))
        require(phases == reference['phases'] and pushes == reference['pushes'] and
                rig['invalid'] == 0 and rig['frames'] == 4640 and rig['paused'] == 15
                and rig['seams'] > 0 and 'PASS consecutive solved world records' in console,
                'Streamed inputs, contacts or interactions changed')
        record = signature, [rig[k] for k in fields]
        if stable is None:
            stable = record
        require(record == stable, 'Changed forest pose or contact history')
        if mode == 'D':
            choices = [rig[k] for k in ('reviews','review_entries','supports','equal_height',
                                         'impact_entries','impact_members','load_members')]
            if decisions is None:
                decisions = choices
            require(choices == decisions, 'Different streamed gameplay work')
        results.append(world)
        previous.append(stamp)
    return results


ORDINARY = ('zombie_residency_lifecycle', 'zombie_collision_cloud', 'corpse_restore_cost',
            'zombie_ragdoll_reactivation')


def ordinary(entries):
    for name, entry in zip(ORDINARY, entries, strict=True):
        _, run, log = old.checked_capture(entry)
        result = run['result']
        cmd = run['command']
        require(cmd[5] == '--headless' and cmd[9] == 'res://tests/' + name + '.gd'
                and cmd[11] == '--temporary' and cmd[15:] == old.FIXED[:2]
                and result['private_desktop'] and result['passed'] and not result['exit_code']
                and result['runtime_slot']['qualified'] and b'failures=0' in log, 'Ordinary check changed')


def table(heading, rows):
    def row(fields):
        require(len(fields) == len(heading), 'Wrong column count')
        return '| ' + ' | '.join(map(str, fields)) + ' |'
    return '\n'.join([row(heading), '|'+'---|'*len(heading), *(row(r) for r in rows)])


def tables(full, grouped, worlds):
    labels = ('B1','B2','D1','D2')
    costs = {label:old.cost(sample) for label, sample in zip(labels, full, strict=True)}
    blocks = []
    for head, *rows in old.costs({'work':costs}):
        blocks.append(table(['Run', *head], rows))
    direct = []
    for label, data in zip(labels, full, strict=True):
        p = data[1]
        audit, rest = p['audit'], p['rest_us']
        reorder = compare_fixed(full[0], data)
        direct.append([label, *reorder, audit['collect_us'], audit['max_us'], *map(sum, rest),
                       max(map(max, rest)), p['clean_us'], audit['bytes_per_rig_limit']])
    blocks.append(table(['Run', 'Live order Δ', 'Reload order Δ', 'Collect µs', 'Max µs',
                         'Live rest µs', 'Saved rest µs', 'Max rest µs', 'Head build µs', 'Rig bytes'], direct))
    rows = []
    for (mode, rate, primed), data in zip(GROUPS, grouped, strict=True):
        case = data['cases'][0]
        service = case['service'][1:]
        per_draw = {}
        for _, draw, _, duration in service:
            per_draw[draw] = per_draw.get(draw,0) + duration
        times = [r[3] for r in service]
        rows.append([mode, 'Primed' if primed else 'Empty', rate, case['published'],
                     len(set(row[1] for row in service)), sum(v > 750 for v in times), max(times),
                     sum(v > 750 for v in per_draw.values()), max(per_draw.values())])
    blocks.append(table(['Mode', 'Model cache', 'Draw Hz', 'Visible tick', 'Draws', 'Ticks >750 µs',
                         'Max tick µs', 'Draws >750 µs', 'Max draw µs'], rows))
    streamed = []
    for label, world in zip(labels, worlds, strict=True):
        rig, lease = world['contacts'], world['lease']
        streamed.append([label, rig['points'], rig['maximum'], rig['packet_peak'], rig['seams'],
                         rig['collect_us'], rig['max_us'], lease['overruns'], lease['peak_us']])
    blocks.append(table(['Forest', 'Fresh points', 'Max body', 'Max rig', 'Seams',
                         'Collect µs', 'Max µs', 'Grants >750 µs', 'Max grant µs'], streamed))
    return '\n\n'.join(blocks)


def verify_set(captures, members):
    require(len(captures) == 24, 'Expected 14 component runs, two route, four streamed and four ordinary checks')
    full, grouped = analyze(captures[:14], route='full')
    _, run, _ = old.checked_capture(captures[0])
    pin = run['fixed_inputs']
    for path, sha in pin['resident'].items():
        require(members[path] == sha, 'Unmatched archived test or launcher')
    for path, sha in pin['binding']['files'].items():
        require(members['.build/resident_world/'+path] == sha, 'Unmatched archived binding')
    for path, sha in members.items():
        name = path.split('/')[-1]
        if name in pin['binding']['inputs']:
            require(sha == pin['binding']['inputs'][name], 'Changed native input')
        if path in pin['sources']:
            require(sha == pin['sources'][path], 'Changed game source')
    reference, reference_members = archive('reference')
    guard, guard_members = archive('guard')
    check_streamed(reference[10], reference_members)
    check_streamed(guard[14], guard_members, False)
    validate_regression(guard[15], old.checked_capture(guard[0])[1]['fixed_inputs'])
    changed = check_routes(captures[14:16], guard, full, pin, reference)
    proof = verify_forest(captures[16:20], pin)
    ordinary(captures[20:24])
    return full, grouped, proof, changed


def check_text(full, grouped, worlds, captures, text):
    start, end = '<!-- resident-authority -->', '<!-- /resident-authority -->'
    require(text.count(start) == text.count(end) == 1 and
            text.partition(start)[2].partition(end)[0] == '\n' + tables(full, grouped, worlds) + '\n',
            'Changed authority tables')
    require(all(text.count(stamp) == 1 for stamp, _, _ in captures), 'Missing evidence ID')
    require('**Adoption blocked.**' in text and '1 of 2' in text, 'Do not promote a component result')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true', help='Also verify the published tables and receipt IDs')
    args = parser.parse_args()
    entries, members = archive('owner')
    fixed, grouped, worlds, changed = verify_set(entries, members)
    prior, _ = archive('schedule')
    baseline, schedules = analyze(prior)
    for before, after in zip(baseline, fixed, strict=True):
        compare_fixed(before, after)
    for before, after in zip(schedules, grouped, strict=True):
        compare_schedule(before, after, not after['authorized'])
    if args.check:
        source = BASE.parents[1]/'docs/RUNTIME_M2_AUTHORITY.md'
        check_text(fixed, grouped, worlds, entries, source.read_text(encoding='utf-8-sig'))
    else:
        sys.stdout.reconfigure(encoding='utf-8')
        print(tables(fixed, grouped, worlds))
    print('M2.5 rule checks passed. Two matched series, 120 contact records per candidate pair, '
          'three draw rates, two model histories, interrupted report, '
          f'{len(changed)} historical second-actor differences reproduced, '
          f'{len(worlds)} x {worlds[0]["contacts"]["frames"]} active forest records and four ordinary checks. '
          'Preparation and full-step cost still block adoption. No comparison spent.')


if __name__ == '__main__':
    main()
