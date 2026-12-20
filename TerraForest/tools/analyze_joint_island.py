# SPDX-License-Identifier: 0BSD
"""Offline review of the island recordings, handoff, partial activity and joint axes."""
import argparse
from collections import Counter
import math
import struct

import analyze_joint_contact as prior
from run_joint_piles import audit, console, require, receipt, payload
from analyze_joint_piles import trial
from analyze_joint_contact import piles, jc

# Authored symmetrical half-spans, degrees (swing, twist). The forearms,
# wrists and ankles have two independent swing limits in the joint frame.
LIMITS = (None, (24,20), (30,32), *((75,45),(55,8),(30,18))*2, *((45,25),(55,8),(25,12))*2)


def rotate(basis, x):
    return tuple(basis[0][i]*x[0]+basis[1][i]*x[1]+basis[2][i]*x[2] for i in range(3))


def normalized(x):
    magnitude = math.hypot(*x)
    require(abs(magnitude-1.) < 1.e-4, 'Scaled joint axis')
    return tuple(v/magnitude for v in x)


def axes(raw, p):
    _, (_, geometry) = audit.value(raw, p)
    initial = [audit.rig.vectors(m[2], 12) for m in geometry]
    result = []
    for i in range(1, 15):
        a, b = initial[i], initial[audit.PARENTS[i]]
        parent = []
        for v in a[5:8]:
            w = rotate(a[9:], v)
            parent.append(tuple(audit.dot(w, u) for u in b[9:]))
        result.append((parent, a[5:8]))
    return result


def deviation(x, y, i):
    """Signed swing and twist excess. Positive means outside the authored interval."""
    a = tuple(normalized(v) for v in x)
    b = tuple(normalized(v) for v in y)
    dot = audit.dot
    u = tuple(dot(b[0], v) for v in a)
    require(u[0] > -1+1.e-10, 'Antiparallel twist axes')
    twist = abs(math.atan2(dot(a[2], b[1])-dot(a[1], b[2]), dot(a[1], b[1])+dot(a[2], b[2])))
    if audit.JOINTS[i] == 2:
        swing = math.atan2(math.hypot(*u[1:]), u[0])
    else:
        swing = 2*math.atan2(max(abs(v) for v in u[1:]), 1+u[0])
    limit, axial = LIMITS[i]
    return math.degrees(swing)-limit, math.degrees(twist)-axial


def angular(stamp):
    """All complete steps. Keep an incomplete reference stop separate."""
    samples = payload(console(stamp), 'PHYSICAL_RESULT ')['steps']
    frames, cache = {}, {}
    peak = {}
    counts = Counter()
    for raw in audit.rows(stamp):
        _, t, label, p = audit.safety.key(raw)
        if label.startswith("geometry/"):
            frames[int(label[9:])] = axes(raw, p)
        if not label.startswith('solve/') or t >= samples:
            continue
        actor = int(label[6:])
        q = audit.poses(raw, p)
        phase = 'settle' if t < 722 else 'push' if t < 962 else 'withdraw'
        for i, (par, chi) in enumerate(frames[actor], 1):
            k, l = i*6, audit.PARENTS[i]*6
            token = q[l+1:l+4], q[k+1:k+4]
            key = actor, i
            if key not in cache or cache[key][0] != token:
                a, b = token
                cache[key] = token, deviation([rotate(a,v) for v in par], [rotate(b,v) for v in chi], i)
            counts['samples'] += 1
            for tag, d in zip(('swing', 'twist'), cache[key][1]):
                name = phase+'_'+tag
                peak[name] = max(peak.get(name, [0]), [round(d, 5), t, actor, audit.NAMES[i]])
                counts[tag+'_above_one_degree'] += d > 1.
    require(counts['samples'] == 112*samples, 'Missing angular samples')
    return dict(peak=peak, counts=dict(counts))


def hand(stamp, label):
    """Recheck the prior pose and the same six displacements even without contacts."""
    start = 762 if label == 'ground_pile' else 1017
    tick = 757 if label == 'ground_pile' else 1015
    i = audit.NAMES.index('RightHand')
    trunk = audit.NAMES.index('Spine2')
    offsets, changes, owners = {}, [], Counter()
    previous = None
    for raw in audit.rows(stamp):
        _, t, key, p = audit.safety.key(raw)
        if key == 'geometry/4':
            shapes = piles.clouds(raw, p)
        if t >= start+6:
            break
        if key != 'solve/4' or t < tick:
            continue
        q = audit.poses(raw, p)
        h = q[6*i:6*i+4]
        if t in (tick, start-1, start):
            body = [audit.project(q[6*trunk:6*trunk+4], v) for v in shapes[trunk][1]]
            palm = [audit.project(h, v) for v in shapes[i][1]]
            clearance, _ = prior.witness(body, palm, 0, [418,424,439,514])
            # Nonpositive separating projections give no information about overlap.
            offsets[t] = max(0., clearance)
        if t >= start:
            require(previous and t == start+len(changes), 'Lost hand interval')
            d = max(math.dist(audit.project(h, v), audit.project(previous, v)) for v in shapes[i][1])
            changes.append((math.dist(h[0], previous[0])*1000, d*1000))
            for bone, peer, *_ in audit.manifold(*audit.packet(raw, p)):
                if bone == audit.BONES[i]:
                    owners['all'] += 1
                    owners['own_torso'] += int(peer == 4*128+audit.BONES[trunk])
        previous = h
    require(len(changes) == 6 and len(offsets) == 3, 'Incomplete recorded hand window')
    return dict(path=sum(r[0] for r in changes), peak=max(r[0] for r in changes),
                material=max(r[1] for r in changes), contacts=dict(owners), clearance=offsets)

def difference(raw, now):
    """Distinguish a changed transform from a callback-order permutation."""
    _, _, _, p = audit.safety.key(raw)
    require(now[:p+32] == raw[:p+32] and now[p+32+1080:] == raw[p+32+1080:],
            'Identity, sleep or contact packet changed')
    a, b = audit.poses(raw, p), audit.poses(now, p)
    require(a[4::6] == b[4::6] and a[5::6] == b[5::6], 'Velocity changed')
    return dict(pelvis_um=math.dist(a[0], b[0])*1e6,
                worst_um=max((math.dist(x, y)*1e6, audit.NAMES[i])
                             for i, (x, y) in enumerate(zip(a[::6], b[::6]))),
                bytes=sum(x != y for x, y in zip(raw, now, strict=True)))


def impact(stamp):
    """Include the interrupted actor from the safety witness, outside the complete-pose sweep."""
    log = console(stamp)
    data = payload(log, 'PHYSICAL_RESULT ')
    witness = trial.failure_witness(data, log, 'pile')
    slot, stop = witness['id'], witness['tick']
    require((slot, stop) == (3, 41), 'Lost elevated witness')
    index = audit.NAMES.index('RightHand')
    path = []
    def probe(q, events):
        i, k = 6*index, 6*audit.PARENTS[index]
        one, two = frames[index-1]
        a = [rotate(q[k+1:k+4], v) for v in one]
        b = [rotate(q[i+1:i+4], v) for v in two]
        swing, twist = deviation(a, b, index)
        _, _, x, y, _ = joint
        gap = math.dist(audit.project(q[i:i+4], x), audit.project(q[k:k+4], y))
        points = Counter((bone, peer) for bone, peer, *_ in events
                         if bone in (audit.BONES[index], audit.BONES[audit.PARENTS[index]]))
        path.append([gap*1000, swing, twist, [[*pair, n] for pair, n in sorted(points.items())]])
    for raw in audit.rows(stamp):
        _, tick, label, p = audit.safety.key(raw)
        if label == 'geometry/'+str(slot):
            frames = axes(raw, p)
            joint = audit.links(raw, p)[index-1]
        elif label == 'solve/'+str(slot) and tick >= stop-4:
            probe(audit.poses(raw, p), audit.manifold(*audit.packet(raw, p)))
    poses = [v for m in witness['members'] for v in audit.rig.vectors(m[-1], 20)[14:]]
    probe(poses, audit.manifold(audit.rig.raw(witness['contacts']), witness['peers']))
    last = jc.history(log)[-1]
    require(len(path) == 5 and last[0] == stop+5 and last[10:12] == [1,0] and last[16:18] == [1,1]
            and abs(path[-1][0]-last[12]*1000) < .001, 'Unexpected stopped solve')
    return path

def callback_order(stamp):
    """Unpack the recorded enumeration trailer separately from the canonical solve."""
    run = receipt(stamp)[0]
    blob = trial.cases.recording(stamp, run['observed_sha256'])
    offset = 0
    while offset < len(blob):
        size, n = struct.unpack_from('<II', blob, offset)
        offset += 8
        require(4 <= size <= 2**21 and 0 < n <= 2**22 and offset+n <= len(blob), 'Bad frame')
        block = audit.safety.zstd.decompress(blob[offset:offset+n])
        offset += n
        require(len(block) == size, 'Truncated block')
        at = 0
        while at < size:
            length, = struct.unpack_from('<I', block, at)
            at += 4
            end = at+length
            require(4 <= length <= 2**20 and end <= size, 'Bad record')
            extra, = struct.unpack_from('<I', block, end-4)
            require(extra % 4 == 0 and extra <= length-4, 'Bad trailer')
            order = block[end-4-extra:end-4]
            require(sorted(i for i, in struct.iter_unpack('<I', order)) == list(range(extra//4)),
                    'Wrong contact order')
            yield order
            at = end


def order_changes(a, b):
    # Compare only after confirming exact equality of the decoded gameplay rows.
    return sum(x != y for x, y in zip(callback_order(a), callback_order(b), strict=True))


def repeat_stop(room, runs, mode):
    """Audit the rejected fifth process. It consumed the fourth process's file.
    This is not a second output recording or a successful repeat.
    """
    modes = trial.PROTOCOLS[mode]
    require(len(runs) == 5, 'Missing stopped replay')
    refs = {}
    for i, stamp in enumerate(runs[:4]):
        row = trial.read(stamp, room, modes[i], runs[:i], refs.get(modes[i]))
        require(row[1] == receipt(runs[0])[0]['fixed_inputs'], 'Different replay inputs')
        refs[modes[i]] = row
    base = refs[modes[4]]
    pin, run, log, data = trial.cases.read(runs[4], room, 'M', runs[:4], base, stopped=True, joint=modes[4])
    require(base[1] == pin and run['observed_sha256'] == base[2] == run['reference_sha256']
            and not base[3]['failure'], 'Different replay target')
    stopped, t, n, f, info = data['failure']
    require(stopped == room and t == data['steps'] and f == t+5 and n == data['rows']
            and info[0] == 'different' and info[1].startswith('solve/'), 'Wrong rejection')
    telemetry = trial.telemetry(log, modes[4])
    records = jc.history(log)
    require(telemetry['last'] == f and records[-1][0] == f, 'Lost stopped solve')
    baseline = jc.history(console(base[0]))
    def comparable(r):
        return r[:14]+r[15:]
    first = next((r[0]-5 for r, s in zip(records, baseline) if comparable(r) != comparable(s)), None)
    label, offset, expected, actual = info[1:]
    raw = next(r for r in audit.rows(base[0]) if audit.safety.key(r)[1:3] == (t,label))
    p = audit.safety.key(raw)[3]
    x, y = bytes.fromhex(expected), bytes.fromhex(actual)
    entry, = [r.split() for r in log.splitlines() if r.startswith('CONTACT_DIFFERENCE ')]
    now = audit.rig.raw(entry[1])
    require(len(x) == len(y) == 32 and x[0] != y[0] and raw[offset:offset+32] == x
            and p+32 <= offset < p+32+1080 and now[:offset] == raw[:offset]
            and now[offset:offset+32] == y, 'Wrong first differing pose')
    delta = difference(raw, now)
    index, byte = divmod(offset-p-32, 4)
    member, component = divmod(index, 18)
    field, axis = divmod(component, 3)
    return dict(step=t, label=label, offset=offset, member=audit.NAMES[member], byte=byte,
                field=field, axis=axis, first_history=first,
                permutations=data['permutations'], first_order=data['first_permutation'][:3],
                counts=[r[:12] for r in (baseline[len(records)-1], records[-1])],
                delta=delta)

def costs(stamp, stop):
    """Use whole steps at the same indices and keep unequal suffixes separate."""
    timing = piles.schedule(stamp, stop)
    log = console(stamp)
    report = payload(log, 'PHYSICAL_RESULT ')
    hz, _, _, clock = audit.safety.clocks(log, trial.observations(report))
    require(1 < stop <= len(clock), 'Invalid shared interval')
    timing['common'] = audit.metrics(clock[1:stop], hz)
    counters = trial.telemetry(log, receipt(stamp)[0]['joint_solver'])
    if counters and counters['active']:
        charged = {r[0]:r[14] for r in jc.history(log)}
        require(charged.keys() <= set(r[0] for r in clock)
                and sum(charged.values()) == sum(counters['ns'][1:4]), 'Bad interval coverage')
        # Sum of worker times is deliberately generous. Give every unplaced
        # nanosecond to the cheapest remaining overrun, including opening work.
        extra = counters['ns'][0]+counters['guard']['ns']
        timing['credit'] = prior.account(clock[1:], hz, charged, extra)
        timing['ns'] = counters['ns']
        timing['guard_ns'] = counters['guard']['ns']
    return timing


def profile(stamp, label, check_engine):
    log = console(stamp)
    data = payload(log, 'PHYSICAL_RESULT ')
    result = piles.geometry(stamp, series=[])
    count = data['steps']
    marks = [m for m in prior.MARKERS[label] if m[0] < count]
    result.update(wake=prior.wake_state(stamp, check_engine), poses=prior.checkpoints(stamp, marks),
                  angles=angular(stamp))
    if label != 'pile' and count > (767 if label == 'ground_pile' else 1022):
        result['hand'] = hand(stamp, label)
    return result


def compare(label, baseline, runs, standard=None):
    pulse = label == 'partial'
    require(len(runs) in (4, 5, 6) and len(baseline) == (0 if pulse else 2), 'Wrong schedule length')
    room = 'ground_pile' if pulse else label
    first, active = runs[0], runs[3]
    inputs = receipt(first)[0]['fixed_inputs'].copy()
    if pulse:
        require(standard and all(inputs == receipt(s)[0]['fixed_inputs'] for s in standard),
                'Ground pile input changed')
        prefix = [prior.probe_prefix(standard[0], runs[0]), piles.first_difference(standard[3], runs[3])]
        if prefix[1] and prefix[1][1][1] < 722:
            index = prefix[1][0]
            pair = [next(r for j, r in enumerate(audit.rows(s)) if j == index) for s in (standard[3], runs[3])]
            prefix.append(difference(*pair))
    else:
        require(trial.batch(room, False, baseline), 'Bad original controls')
        inputs['engine'] = inputs.pop('joint_build')['reference']
        require(inputs == receipt(baseline[0])[0]['fixed_inputs'], 'Different game inputs')
        require(piles.first_difference(baseline[0], first) is None, 'Steam and private control differ')
        for tag in ('PHYSICAL_RESULT ', 'PHYSICAL_LIMIT '):
            a, b = [console(s) for s in (baseline[0], first)]
            if tag in a or tag in b:
                x, y = payload(a, tag), payload(b, tag)
                if tag == 'PHYSICAL_RESULT ':
                    require(all(x[k] == y[k] for k in ('steps', 'rows', 'contacts', 'cases', 'failure')),
                            'Reference outcome differs')
                else:
                    require(x == y, 'Reference stopped pose differs')
        prefix = None
    mode = 'island_wake' if pulse else 'island'
    mismatch = repeat_stop(room, runs, mode) if len(runs) == 5 else None
    complete = not mismatch and trial.batch(room, True, runs, mode)
    require(complete == (len(runs) == 6), 'Bad treatment length')
    stop = min(trial.observations(payload(console(s), 'PHYSICAL_RESULT ')) for s in baseline+runs[:4])
    t = trial.telemetry(console(active), receipt(active)[0]['joint_solver'])
    return dict(complete=complete, rejection=mismatch, prefix=prefix, stop=stop, solver=t,
                contacts=prior.compare_contacts(first, active), first=trial.first_change(first, active),
                costs={s:costs(s, min(stop, trial.observations(payload(console(s), 'PHYSICAL_RESULT ')))) for s in baseline+runs},
                control=profile(first, label, False), treatment=profile(active, label, True))


REVIEW = {
    'pile': (['20261220T090045964438Z', '20261220T090238970372Z'],
        ['20261220T090415231522Z', '20261220T090426164922Z', '20261220T090434616955Z',
         '20261220T090442953659Z']),
    'ground_pile': (['20261220T090321085203Z', '20261220T090340383049Z'],
        ['20261220T090518935636Z', '20261220T090537360751Z', '20261220T090553132258Z',
         '20261220T090607820060Z', '20261220T090626219851Z']),
    'partial': ([],
        ['20261220T090711343954Z', '20261220T090729944820Z', '20261220T090749357597Z',
         '20261220T090804132348Z', '20261220T090819963733Z', '20261220T090838237864Z']),
}


def verify(label, record):
    """Lock failures as well as successes. A valid review does not qualify the solver."""
    base, subject = record['control'], record['treatment']
    flags = subject['wake']
    numbers = record['solver']
    contacts = record['contacts']
    phases = list(subject['phases'].values())
    angles = subject['angles']['counts']
    expected = {
        'pile': (101.585, 140.931, 4592, 338, 261, 62, 54),
        'ground_pile': (64.186, 63.016, 121184, 5919, 4056, 8567, 625),
        'partial': (64.186, 63.016, 121184, 5960, 4080, 8213, 643),
    }
    observed = (round(max(x['joint'][0] for x in phases), 3),
                round(max(x['depth'][0] for x in phases), 3), angles['samples'],
                angles['swing_above_one_degree'], angles['twist_above_one_degree'],
                contacts['counts']['feature'], numbers['stalled'])
    require(observed == expected[label] and not numbers['guard']['pairs'], 'Different physical outcome')
    require(record['complete'] == (label == 'partial') and flags['possible_mappings'] > 0
            and contacts['first']['pose'] == ([9, 0] if label == 'pile' else [7, 1]),
            'Changed treatment coverage')
    if label == 'pile':
        require(base['stopped'][:2] == ['pile', 53] and subject['stopped'][:2] == ['pile', 41]
                and record['order'] == 37 and record['impact'][-1][-1] == [[38, 161, 3]],
                'Missing actor impact')
    else:
        require(not subject['stopped'] and phases[0]['last_sleep_count'] == 120
                and sum(p['joints'] for p in phases) == 121184
                and len(subject['drop_mm']) == 8 and min(subject['drop_mm']) > 60
                and any(sum(state) == 120 for _, state in subject['poses']['withdrawal'])
                and subject['hand']['material'] < 1., 'Incomplete safety evidence')
        if label == 'ground_pile':
            bad = record['rejection']
            require(not base['stopped'] and record['order'] == 4082 and
                    (bad['step'], bad['label'], bad['offset'], bad['first_history']) == (51, 'solve/7', 84, None)
                    and bad['delta']['bytes'] == 228, 'Missing pose mismatch')
        else:
            require(base['stopped'][:2] == ['ground_pile', 1037] and record['prefix'][:2] ==
                    [5787, [425, ['ground_pile', 51, 'solve/7'], ['ground_pile', 51, 'solve/7'], 88]]
                    and [x[0]-5 for x in flags['partials']] == list(range(722,728))
                    and flags['first_awake'] == [0,0,0,0,0,10,15,2] and flags['full'] == 722
                    and flags['wake_series'][6] == [728, [15,15,0,0,0,15,15,15]]
                    and round(subject['poses']['markers'][0][3], 3) == .775,
                    'Lost partial components or changed pre-impulse history')
    over = [record['costs'][s]['after_opening']['over'] for s in REVIEW[label][1][3:5]]
    require(over == {'pile':[0], 'ground_pile':[37,1], 'partial':[36,31]}[label],
            'Different step timing evidence')
    print(label, 'record verified, peak gap and depth (mm)', *observed[:2], 'over 3 ms after opening', over)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true', required=True)
    parser.parse_args()
    stamps = [s for group in REVIEW.values() for series in group for s in series]
    require(len(stamps) == len(set(stamps)) == 19, 'Missing or duplicate capture')
    for label, (steam, runs) in REVIEW.items():
        standard = REVIEW['ground_pile'][1] if label == 'partial' else None
        record = compare(label, steam, runs, standard)
        if steam:
            record['order'] = order_changes(steam[0], runs[0])
        if label == 'pile':
            record['impact'] = impact(runs[3])
        verify(label, record)
    print('Archived failures confirmed. No gameplay or timing qualification.')


if __name__ == '__main__':
    main()
