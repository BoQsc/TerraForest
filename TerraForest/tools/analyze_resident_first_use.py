# SPDX-License-Identifier: 0BSD
"""Reproduce the first-use decision from retained evidence, without launching Godot."""
import argparse
import hashlib
import json
import re
import sys

import analyze_resident_authority as authority
import analyze_resident_recovery as old
from analyze_resident_recovery import BASE, load_manifest, payload, require

HERE = BASE.parents[1]
LABELS = ('D1', 'D2', 'D3', 'F1', 'D4', 'F2')
STAGES = {'controls': 'DD', 'parked': 'F', 'placement': 'DF', 'shell': 'F',
          'population': 'DF', 'unbound': 'DF'}
LENGTHS = (252, 38, 12)
RATES = (30, 60, 120)
SCHEDULE = [(mode, rate, prime) for prime in (False, True) for rate in RATES for mode in 'DF']
FIXTURE = 'resident_first_use'
STREAM = 'resident_authority_forest'
GROUP = 'resident_authority'


def archive(stage):
    require(stage in (*STAGES, 'owner'), 'Unknown owner')
    path = BASE.parent/'retained_artifacts'/f'resident-first-use-{stage}-20261217.archive.json'
    record = load_manifest(path)
    info = record['provenance']
    require(info['base'] == 'fe6e2e4f' and info['owner'] == 'resident-first-use'
            and info['scored'] is False, 'Different build owner or scored run')
    files = {f['path']: f['sha256'] for f in record['files']}
    captures = info['captures']
    require(captures and len(set(v[0] for v in captures)) == len(captures), 'Duplicate capture')
    for stamp, sha, _ in captures:
        require(files.get(f'reports/checks/{stamp}/run.json') == sha, 'Untracked capture')
    return captures, files


def qualify(entry, mode, previous, scene=FIXTURE, rate=60, saved=None, primed=False):
    stamp, run, log = old.checked_capture(entry)
    flags = [*old.FIXED, old.FLAGS['B'], authority.SWITCH]
    if scene == FIXTURE:
        flags.append('--authority-route')
    elif scene == GROUP:
        if primed:
            flags.append('--authority-primed')
        flags.append('--authority-input=' + saved)
    elif scene == STREAM:
        flags = [*old.FIXED[:2], '--forest', '--gameplay-construction', '--no-zombies',
                 '--tf-world-residents', '--tf-collision-readiness', old.FLAGS['B'],
                 '--authority-forest', authority.SWITCH]
    else:
        raise ValueError('Unknown workload')
    if mode == 'F':
        flags.append('--tf-first-use')
    cmd, result, pin = run['command'], run['result'], run['fixed_inputs']
    require(mode in ('D','F') and run['mode'] == mode and run['previous'] == previous
            and run['scope'] == scene and run['verified_after'] and result['passed']
            and not result['diagnostics'] and result['exit_code'] == 0
            and result['private_desktop'] and result['runtime_slot']['qualified'], 'Unqualified process')
    power = result['process_observer']
    require(power['passed'] and len(power['rows']) >= 2 and
            all(r[1:3] == [1, old.QUIET] for r in power['rows']), 'Different power conditions')
    token = re.fullmatch(r'--world-slot=check_([0-9a-f]{32})', cmd[12])
    script = f'tests/{scene}.gd'
    require(cmd[1:12] == ['--path', str(HERE), '--log-file', str(BASE/stamp/'engine.log'),
                          '--headless', '--fixed-fps', str(rate), '--script',
                          'res://'+script, '--', '--temporary'] and token and
            cmd[13:] == ['--derived-cache=user://' + scene + '_' + token[1],
                         '--check-evidence-dir=' + str(BASE/stamp), *flags], 'Changed workload')
    require(result['launch_inputs']['sha256'] == hashlib.sha256(json.dumps(pin,sort_keys=True).encode()).hexdigest()
            and run['engine_sha256'] == pin['engine'] and run['test_sha256'] == pin['resident'][script],
            'Input drift')
    return (cmd[0], pin), log.decode('utf-8-sig')


def timeline(rows, first, count):
    """QPC, main cycles, CPU, context switches, wait bitmap, core, pool cycles and CPU."""
    require(len(rows) == count, 'Missing intervals')
    previous = None
    for i, row in enumerate(rows):
        stamps = row[2:]
        require(row[:2] == [first+i, first+i-1] and len(stamps) == 7
                and all(len(s) == 9 and 0 < s[0] <= s[1] for s in stamps), 'Invalid frame or stamp')
        for left, right in zip(stamps, stamps[1:]):
            require(left[1] <= right[0] and all(left[k] <= right[k] for k in (2,3,4)),
                    'Clock or counter reversal')
        require(all(stamps[0][k] <= stamps[-1][k] for k in (7,8)) and
                (previous is None or previous <= stamps[0][0]), 'Overlapping timeline')
        previous = stamps[-1][1]


def segments(row):
    # The last stamp closes after receipt. Include its sampling time exactly once.
    edges = [s[0] for s in row[2:-1]] + [row[-1][1]]
    return [b-a for a,b in zip(edges, edges[1:])]


def complete(report, expected, catches=False):
    s = report['completion']
    require(s['enabled'] and s['armed'] == s['missing'] == s['pending'] == s['late'] == 0
            and s['attached'] == s['solved'] == expected and s['withdrawn'] == 0
            and (s['catch_up'] > 0) == catches and s['max_us'] >= s['max_tail_us'] >= s['max_receive_us'],
            'Incomplete engine boundary or first reader')


def queues(c, size, discarded, edited):
    require(c['submitted'] == c['dequeued'] == c['launches'] == c['joined'] == size and
            c['queued'] == c['launch_failures'] == c['outstanding'] == c['held'] == 0 and
            c['discarded'] == discarded and c['invalidations'] == edited and
            c['queue_high'] == min(2, size) and c['overlap_dispatches'] == int(size > 1),
            'Missing or retained reader')


def read_pair(log, mode):
    x = payload(log, 'RESIDENT_RESULT ')
    f = payload(log, 'FIRST_RESULT ')
    require('RESIDENT_FIRST passed=true' in log and x['managed'] and f['enabled'] == (mode == 'F')
            and len(x['costs']) == 161 and len(x['states']) == 160 and x['qpc'] > 0
            and len(x['restore']['states']) == 12 and len(x['restore']['steps']) == 88
            and len(f['admissions']) == 8 and f['route'] == [12,12,5]+[0]*158,
            'Lost due turns or changed navigation')
    require([p['name'] for p in f['pressure']] == ['both','changed','full']
            and [len(p['geometry']) for p in f['pressure']] == [2,1,1]
            and all(len(p['states']) == 11 for p in f['pressure'])
            and f['events'] == [[i, False, False, 59] for i in range(5)], 'Missing pressure coverage')
    for count, frozen, rows in [(48,18,f['ordered']), (12,3,f['restored'])]:
        require(len(rows) == count and [i for i,r in enumerate(rows) if r[0]] == list(range(frozen,frozen+3))
                and all(len(row) == 3 and all(re.fullmatch('[a-f0-9]{64}', h) for h in row[1:]) for row in rows),
                'Incomplete post-solve record')
    return x, f


def pressure_signature(case):
    states = []
    for i, actors in enumerate(case['states']):
        if i < 2:
            states.append(actors)
            continue
        row = []
        for j, state in enumerate(actors):
            if j == 1 and case['name'] != 'both':
                require(len(state) == 1, 'Expected one live actor')
                row.append(state)
            else:
                require(len(state) == 3 and len(state[2]) == 3 and not state[2][0], 'No fresh ordered contact')
                row.append([state[0], state[2]])
        states.append(row)
    return case['geometry'], states


def compare(reference, sample, full=True):
    # Raw engine enumeration is separately counted. Compare every complete
    # authority packet, including the reviewed support choice and repeats.
    control, base = reference
    x, f = sample
    require(all(x[k] == control[k] for k in ('events','instances','slides','contacts'))
            and all(l[:3] == r[:3] for l,r in zip(x['states'],control['states'],strict=True)),
            'Changed actor, slide or solved pose')
    require(all(x['restore'][k] == control['restore'][k] for k in
                ('handoff','identity','pending','published','save')) and
            all(l[0] == r[0] for l,r in zip(x['restore']['states'],control['restore']['states'],strict=True)),
            'Changed restore, timing or delivery')
    require(all(f[k] == base[k] for k in ('initial','ordered','restored','route','events','checks'))
            and f['sample']['geometry'] == base['sample']['geometry']
            and all(pressure_signature(l) == pressure_signature(r)
                    for l,r in zip(f['pressure'],base['pressure'],strict=True)), 'Changed contacts or geometry')
    if full:
        require(f['binding'] == base['binding'] and
                all(f['deferred'][k] == base['deferred'][k] for k in ('published','writes','history','geometry')),
                'Changed admission fields, physical member or downstream store')
    for l,r in zip(f['worlds'],base['worlds']):
        require(l['ownership'] == r['ownership'] and
                all(l['recovery'][k] == r['recovery'][k] for k in r['recovery'] if not k.endswith('_us')),
                'Different ownership or contact service')


def validate(sample, final=True, *, fit_survivors=False):
    x, f = sample
    require(x['slides'] == 616 and x['contacts'] == 2310 and x['restore']['published'] == 75
            and x['restore']['save'] == authority.SOURCE and x['restore']['handoff'] == authority.HANDOFF
            and x['events'] == [['death',112,False,False,59],['available',130,False],['available',133,True]],
            'Reference path changed')
    require(all(v[5] == [[True,1,0,0]]*15 for v in f['initial']) and len(f['initial']) == 2
            and [f['sample']['geometry'][k] for k in ('shapes','bodies','constraints','points')] == [45,15,14,8211],
            'Incomplete physical representation')
    if final:
        require([v[0] for v in f['binding']] == [-1,0,1,111,200,201,164]
                and all(len(v[1]) == 15 and len(v[2]) == 15 and all(len(b) == 6 for b in v[2])
                        for v in f['binding']) and f['deferred']['published'] == 4
                and len(f['deferred']['history']) == 7 and len(f['deferred']['steps']) == 12,
                'Missing admission witness')
    count = 3 if final else 2
    require(len(f['worlds']) == len(f['startup']) == len(f['drain']) == count, 'Missing a world')
    for i, w in enumerate(f['worlds']):
        timeline(w['timeline'], 2+sum(LENGTHS[:i]), LENGTHS[i])
        life, c, r = w['ownership'], w['collision'], w['recovery']
        require(not life['active'] and not life['fault'] and not life['open'] and life['completed'] == LENGTHS[i]
                and life['admitted'] == life['released'] == (4,7,1)[i]
                and r['attached'] == r['retired'] == (2,4,0)[i]
                and life['activated'] == (1,4,0)[i] and life['deaths'] == (1,5,0)[i]
                and r['clipped'] == r['exhausted'] == r['ambiguous'] == r['incomplete'] == 0,
                'Unreleased life or incomplete record')
        # A revalidated left-hand cut keeps 14 bodies and 29 ordered features.
        cut = int(fit_survivors and i == 1)
        require(c['physics_owner'] and c['templates'] == c['rest_batches'] == 1
                and c['bound'] == (2,6,1)[i] and c['selected'] == 12136 and c['source_vertices'] == 12082
                and c['held'] == c['outstanding'] == c['wrong_source'] == c['rejected_threads'] == c['rejected'] == 0
                and c['prepared'] == (1,2+cut,0)[i] and c['shapes'] == (45,90+29*cut,0)[i]
                and c['queries'] == 15+c['shapes'] and c['fallback'] == (0,2-cut,0)[i]
                and c['stale']+cut == c['full'] == c['withdrawn'] == int(i == 1), 'Wrong construction or fallback')
        if f['enabled']:
            complete(w['first'], (2,4,0)[i])
            queues(c, (1,4,0)[i], (0,2-cut,0)[i], int(i==1)-cut)
            s = w['first']['supply']
            require(s['enabled'] and not s['invalid'] and s['limit'] == s['consumed'] == 2
                    and s['registered'] == (2,2,1)[i] and s['misses'] == (0,5,0)[i]
                    and s['placed'] == (2,0,0)[i] and s['ready']+s['consumed'] == s['prepared']
                    and s['ready']+s['pending'] <= 2, 'Unbounded or stale admission')
        else:
            require('first' not in w, 'Unexpected reserve in control')


def pinned(pin, members):
    for path, digest in pin['resident'].items():
        require(members[path] == digest, 'Different archived launcher or test')
    for path, digest in pin['binding']['files'].items():
        require(members['.build/resident_world/'+path] == digest, 'Different isolated build')
    for path, digest in members.items():
        name = path.split('/')[-1]
        if name in pin['binding']['inputs']:
            require(pin['binding']['inputs'][name] == digest, 'Changed native input')
        if path in pin['sources']:
            require(pin['sources'][path] == digest, 'Changed game source')


def verify_pairs(entries, pattern, members):
    previous, out, common = [], [], None
    for entry, mode in zip(entries, pattern, strict=True):
        key, log = qualify(entry, mode, previous)
        if not common:
            common = key
            pinned(key[1], members)
        require(key == common, 'Unmatched fixed pair')
        out.append(read_pair(log, mode))
        previous.append(entry[0])
    return common, out


def history():
    stages = {}
    for name, modes in STAGES.items():
        entries, members = archive(name)
        _, stages[name] = verify_pairs(entries, modes, members)
    controls = stages['controls']
    for c in controls:
        validate(c, False)
        compare(controls[0], c, False)
    first, parked = stages['placement']
    compare(controls[0], first, False)
    for old_sample in [*stages['parked'], parked]:
        require(old_sample[0]['states'][0][0] != first[0]['states'][0][0] and
                old_sample[1]['initial'][0][:2] != first[1]['initial'][0][:2] and
                old_sample[0]['restore']['save'] != first[0]['restore']['save'], 'Lost placement failure')
    def fields(left, right):
        return [i for i,(l,r) in enumerate(zip(left,right,strict=True)) if l != r]
    require(fields(first[1]['binding'][0][1], parked[1]['binding'][0][1]) == [11],
            'Initial capsule discrepancy changed')
    shell, = stages['shell']
    compare(first, shell, False)
    require(shell[1]['binding'][0][1] == first[1]['binding'][0][1] and
            all(fields(l,r) == [5] for l,r in zip(first[1]['binding'][0][2], shell[1]['binding'][0][2], strict=True)),
            'Lost provisional dormant transform failure')
    ref, population = stages['population']
    compare(ref, population, False)
    require(ref[1]['binding'][:-1] == population[1]['binding'][:-1]
            and ref[1]['binding'][-1] != population[1]['binding'][-1], 'Lost warm placement failure')
    ref, unbound = stages['unbound']
    compare(controls[0], unbound, False)
    compare(ref, unbound)
    return controls


def schedule(entries, key):
    prior = authority.archive('owner')[0]
    _, _, log = old.checked_capture(prior[0])
    saved = payload(log.decode('utf-8-sig'), 'RECOVERY_RESULT ')['fixture']
    refs = {}
    for prime, index in [(False,8), (True,11)]:
        _, _, log = old.checked_capture(prior[index])
        refs[prime] = payload(log.decode('utf-8-sig'), 'AUTHORITY_RESULT ')
        authority.check_schedule(refs[prime],30,True,prime)
    require(refs[False]['cases'][0]['handoff'] != refs[True]['cases'][0]['handoff'] == authority.HANDOFF,
            'Model history was erased')
    previous, rows = [], []
    for entry, (mode,rate,prime) in zip(entries,SCHEDULE,strict=True):
        pin, log = qualify(entry, mode, previous, GROUP, rate, saved, prime)
        require(pin == key and 'AUTHORITY_SCHEDULE passed=true' in log, 'Mismatched schedule')
        data = payload(log, 'AUTHORITY_RESULT ')
        require(data['save'] == authority.SOURCE, 'Wrong saved input')
        authority.check_schedule(data,rate,True,prime)
        authority.compare_schedule(refs[prime],data,False)
        report = None
        if mode == 'F':
            report = payload(log, 'FIRST_SCHEDULE ')
            complete(report,6,rate==30)
        previous.append(entry[0])
        rows.append((mode,rate,prime,data,report))
    return rows


def divergence(reference, actual):
    """Each callback has one 32-byte motion digest and one 32-byte contact digest."""
    require(len(reference) == len(actual) and len(reference) > 0 and not len(reference)%64,
            'Invalid streamed history')
    result = []
    for start in (0,32):
        offsets = [i//64 for i in range(start,len(reference),64)
                   if actual[i:i+32] != reference[i:i+32]]
        result.extend([offsets[0] if offsets else None,len(offsets)])
    return result


def streamed(entries, key):
    prior = authority.archive('owner')[0][18]
    _, _, log = old.checked_capture(prior)
    console = log.decode('utf-8-sig')
    phases, pushes, world = authority.world_result(console,True)
    baseline = authority.forest_signature(payload(console, 'FOREST_STREAM '))
    previous, rows = [], []
    for entry,mode in zip(entries,'DFDF',strict=True):
        pin, console = qualify(entry,mode,previous,STREAM)
        require(pin == key, 'Changed streamed inputs')
        a, b, work = authority.world_result(console,True)
        actual = authority.forest_signature(payload(console, 'FOREST_STREAM '))
        require('PASS consecutive solved world records' in console and actual[0] == baseline[0],
                'Missing stream or different home, player, rest or death input')
        counts = {k:v for k,v in work['contacts'].items() if not k.endswith('_us')}
        expected = {k:v for k,v in world['contacts'].items() if not k.endswith('_us')}
        mismatch = divergence(baseline[1],actual[1])
        work['stream'] = dict(diff=mismatch, phases=sum(l!=r for l,r in zip(a,phases,strict=True)),
                              pushes=b, digest=hashlib.sha256(actual[1]).hexdigest(),
                              matched=(a,b)==(phases,pushes) and baseline==actual and counts==expected)
        receipt = None
        if mode == 'F':
            receipt = payload(console, 'FIRST_FOREST ')
            complete(receipt,2)
        previous.append(entry[0])
        rows.append((mode,work,receipt))
    return rows


def ms(ticks, hz):
    return f'{ticks * 1000 / hz:.3f}'


def exceeded(ticks, hz):
    return ticks * 1000 > 3 * hz


def span(row):
    return row[-1][1] - row[2][0]


def cpu(rows):
    return ' / '.join(f'{sum(r[j] for r in rows) / scale:.3f}' for j, scale in
                      [(1,1e6),(3,1e6),(2,1e4),(4,1e4)])


def totals(rows):
    return ' / '.join(f'{sum(r[j] for r in rows):,}' for j in (5,6,7))


def step_cost(row):
    return [span(row), *(row[-1][k]-row[2][k] for k in (2,3,7,8))]


def cost_screen(samples):
    """What remains if a nested, non-overlapping owner interval costs zero?"""
    lines = []
    for event, world, offset in [('cold pair',0,3), ('death',0,115), ('dual death',1,4)]:
        for i, (x,f) in enumerate((samples[3],samples[5]),1):
            c = f['worlds'][0]['collision']
            usec = c['rest_us'] if offset == 3 else (
                c['last']['build_us'] if offset == 115 else f['extra'][0]['delivery']['build_us'])
            hz = x['qpc']
            duration = span(f['worlds'][world]['timeline'][offset])
            left = duration*1000000-usec*hz
            require(0 < left < duration*1000000, 'Invalid construction interval')
            lines.append([f'F{i} {event}',ms(duration,hz),f'{usec/1000:.3f}',ms(left,1000000*hz)])
    return authority.table(['Candidate','Complete ms','Nested Jolt construction ms',
                            'Remainder if construction were free, ms'],lines)


def fixed_tables(samples):
    labels = LABELS
    event, whole, segments_ms, hulls, supply, system, startup, orders = [], [], [], [], [], [], [], []
    stages, late = [], []
    original, base = samples[0]
    for label, (x,f) in zip(labels,samples,strict=True):
        hz = x['qpc']
        def wall(row):
            return ms(span(row), hz)
        live, pressure, *other = [w['timeline'] for w in f['worlds']]
        rows = [*live, *pressure, *(other[0] if other else [])]
        misses = [r for r in rows if exceeded(span(r), hz)]
        event.append([label, *map(wall,[live[3], live[115], live[164+75], live[163], pressure[2],
                                        pressure[4], pressure[16], pressure[28]]),
                      f'{len(misses)} / {len(rows)}'])
        late.append([label, *(', '.join(f'{i} ({wall(r)})' for i,r in enumerate(block)
                                    if exceeded(span(r), hz)) or '—'
                              for block in (live[:164], live[164:], pressure, other[0] if other else []))])
        profile, = f['life']
        stages.append([label, *(sum(p[k] for p in profile)
                                for k in ('scene','parts','anatomy','shape fit','render bake cache',
                                          'ragdoll','animation'))])
        for name, row in [('Admit',live[3]),('Death',live[115]),('Dual',pressure[4])]:
            segments_ms.append([label, name, *(ms(n,hz) for n in segments(row)),
                                row[-1][4] - row[2][4], cpu([step_cost(row)])])
        c = f['worlds'][0]['collision']
        last = c['last']
        rig = f['sample']['activation']
        hulls.append([label,c['compile_us'],c['rest_us'],c['bind_us'],c['capture_us'],
                      last['skin_wait_us'],last['build_us'],last['longest_us'],last['install_us'],
                      rig['activation_us'], f['extra'][0]['delivery'].get('build_us','—')])
        loads = f['admissions']
        for name, records in [('Cold pair',loads[:1]),('Warm pair',loads[1:3]),
                              ('Unstocked',loads[3:]),('Death',x['costs'][112:113]),
                              ('Dual',f['extra'][0]['steps'][2:3])]:
            system.append([label,name,ms(sum(r[0] for r in records),hz),cpu(records),totals(records)])
        # Include every enclosing tick, including cold admission and missed deadlines.
        # Startup and drain are disjoint from these, nested events are not added.
        setup, end = f['startup'], f['drain']
        work = [step_cost(r) for r in rows]
        sw = sum(r[-1][4]-r[2][4] for r in rows)
        peak = max(r[1] for r in f['memory'])
        whole.append([label,ms(sum(r[0] for r in work),hz),sw,cpu(work),
                      f'{peak/2**20:.2f} / {f["peak"]/2**20:.2f}',ms(sum(r[0] for r in work+setup+end),hz)])
        for kind, records in [('Open',setup),('Free',end)]:
            startup.append([label,kind,' / '.join(ms(r[0],hz) for r in records),cpu(records),totals(records)])
        raw = [sum(a[-1]!=b[-1] for a,b in zip(u['states'],v['states'],strict=True))
               for u,v in [(original,x),(original['restore'],x['restore'])]]
        ordered = sum(a != b for key in ('ordered','restored') for a,b in zip(base[key],f[key],strict=True))
        poses = sum(a[2] != b[2] for a,b in zip(original['states'],x['states'],strict=True))
        poses += sum(a[0] != b[0] for a,b in zip(original['restore']['states'],x['restore']['states'],strict=True))
        orders.append([label,*raw,ordered,poses,f['worlds'][0]['recovery']['collect_us']])
        for name,w in zip(('Live','Pressure','Deferred'),f['worlds']):
            if 'first' not in w:
                continue
            s, b = w['first']['supply'], w['first']['completion']
            supply.append([label,name,s['startup_us'],s['registered'],s['register_us'],s['misses'],
                           s['slices'],s['refill_us'],s['overruns'],s['peak_us'],s['peak_stage'],
                           b['solved'],b['max_receive_us']])
    rate = 'Main / pool Mcycles · main / pool CPU ms'
    groups = [
        ('Complete wall time in ms',
         ['Run','Cold pair','Death','Publish','Retire','Warm pair','Dual','Edited','Replaced','Over 3 ms'],event),
        ('Disjoint step intervals in ms',
         ['Run','Event','Actors','Deferred','Timers','Late','Engine','Receive','Switches',rate],segments_ms),
        ('Cold pair controller stages in µs',
         ['Run','Scene','Parts','Anatomy','Fit','Visual packets','Rig','Animation'],stages),
        ('Nested construction in µs',
         ['Run','Compile','Rest','Bind','Capture','Join','Build','Largest','Install','Activate','Both builds'],hulls),
        ('Admission and activation scopes',
         ['Run','Scope','Wall ms',rate,'Net nodes / bytes / objects'],system),
        ('Reserve and completion in µs',
         ['Run','World','Load','Admits','Rig','Miss','Slices','Refill','Over 750','Peak','Stage','Solved','Receive peak'],supply),
        ('Whole worlds',
         ['Run','Step sum ms','Switches',rate,'Peak working set / Godot MiB','With open and free ms'],whole),
        ('Setup and teardown',
         ['Run','Scope','Wall ms by world',rate,'Net nodes / bytes / objects'],startup),
        ('All missed steps by local offset and wall ms',
         ['Run','Live including settle','Reload','Pressure','Deferred'],late),
        ('Raw ordering and complete records',
         ['Run','Live raw Δ','Reload raw Δ','Ordered Δ','Pose Δ','Collect µs'],orders),
    ]
    return '\n\n'.join('### '+title+'\n\n'+authority.table(head, data) for title,head,data in groups)


def follow_through(grouped, worlds):
    rows = []
    for mode,rate,prime,data,receipt in grouped:
        full = data['cases'][0]
        per_draw = {}
        for _, draw, _, duration in full['service'][1:]:
            per_draw[draw] = per_draw.get(draw,0) + duration
        times = [r[3] for c in data['cases'] for r in c['service'][1:]]
        clock = receipt['completion'] if receipt else {}
        rows.append([mode, 'Primed' if prime else 'Empty', rate, full['published'],len(per_draw),max(per_draw.values()),
                     sum(v>750 for v in times),max(times),clock.get('catch_up','—'),
                     clock.get('misses','—'),clock.get('max_us','—')])
    table = authority.table(['Mode','Model','Hz','Tick','Draws','Max draw µs','Ticks >750 µs','Max tick µs',
                             'Catch-up','Steps >3 ms','Peak µs'],rows)
    rows, differences = [], []
    for mode, result, receipt in worlds:
        c, lease = result['contacts'], result['lease']
        data = result['stream']
        differences.append([mode, *('—' if v is None else v for v in data['diff']), data['phases'],
                            ' / '.join(map(str,data['pushes'])), 'Match' if data['matched'] else 'Failed'])
        clock = receipt['completion'] if receipt else {}
        stock = receipt['supply'] if receipt else {}
        rows.append([mode,c['points'],c['seams'],c['collect_us'],c['max_us'],lease['overruns'],lease['peak_us'],
                     stock.get('overruns','—'),stock.get('peak_us','—'),clock.get('misses','—'),clock.get('max_us','—')])
    forest = authority.table(['Mode','Points','Seams','Collect µs','Peak read µs','Over 750 µs','Max grant µs',
                              'Refill >750','Max refill µs','Steps >3 ms','Peak µs'],rows)
    diff = authority.table(['Mode','First motion Δ','Motion Δ','First packet Δ','Packet Δ',
                            'Phases Δ','Push counts','Historical match'],differences)
    return '### Reload and catch-up\n\n'+table+'\n\n### Streamed interaction\n\n'+forest+'\n\n'+diff


def barriers(samples, grouped, worlds):
    """Report each failed deadline independently. Passing the reader never spends a comparison."""
    failed = set()
    for x,f in samples:
        if not f['enabled']:
            continue
        if any(exceeded(span(r), x['qpc']) for w in f['worlds'] for r in w['timeline']):
            failed.add('fixed steps')
        if any(w['first']['supply']['overruns'] for w in f['worlds']):
            failed.add('refill')
    for mode,_,_,data,receipt in grouped:
        if mode == 'F':
            if any(r[3] > 750 for c in data['cases'] for r in c['service'][1:]):
                failed.add('saved preparation')
            if receipt['completion']['misses']:
                failed.add('reload steps')
    for mode,data,receipt in worlds:
        if not data['stream']['matched']:
            failed.add('streamed repeatability')
        if mode == 'F':
            if receipt['supply']['overruns']:
                failed.add('refill')
            if data['lease']['overruns']:
                failed.add('forest preparation')
            if receipt['completion']['misses']:
                failed.add('forest steps')
    return sorted(failed)


def verify_set(entries, members):
    require(len(entries) == 24, 'Expected 4 fixed, 12 reload, 4 forest and 4 ordinary runs')
    controls = history()
    pin, matched = verify_pairs(entries[:4], 'DFDF', members)
    for sample in matched:
        validate(sample)
        compare(controls[0], sample, False)
        compare(matched[0], sample)
    grouped = schedule(entries[4:16], pin)
    worlds = streamed(entries[16:20], pin)
    authority.ordinary(entries[20:])
    return [*controls,*matched], grouped, worlds


def tables(samples, grouped, worlds):
    return fixed_tables(samples)+'\n\n'+follow_through(grouped, worlds)


def check_text(data, entries, document):
    begin, end = '<!-- first-costs -->', '<!-- /first-costs -->'
    require(document.count(begin) == document.count(end) == 1 and
            document.split(begin)[1].split(end)[0].strip() == tables(*data), 'Changed cost tables')
    require(re.findall(r'`(\d{8}T\d{12}Z)`',document) == [r[0] for r in entries],
            'Incomplete receipt order')
    require(cost_screen(data[0]) in document, 'Unmatched construction subtraction')
    require(all(w['stream']['digest'] in document for _,w,_ in data[2]),
            'Unrecorded streamed trajectory')
    require('Blocked by '+', '.join(barriers(*data))+'.' in document, 'Wrong decision record')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true', help='Verify the published tables, timings and capture order')
    parser.add_argument('--require-pass', action='store_true', help='Fail if any local acceptance check failed')
    args = parser.parse_args()
    entries, members = archive('owner')
    data = verify_set(entries, members)
    failures = barriers(*data)
    if args.check:
        check_text(data, entries, (HERE/'docs/RUNTIME_M2_FIRST_COSTS.md').read_text(encoding='utf-8'))
    else:
        sys.stdout.reconfigure(encoding='utf-8')
        print(cost_screen(data[0]))
        print(tables(*data))
    print('Verified first-use evidence. No scored comparison.')
    print('Blocked by '+', '.join(failures)+'.' if failures else 'Review required before adoption.')
    if args.require_pass and failures:
        raise SystemExit(2)


if __name__ == '__main__':
    main()
