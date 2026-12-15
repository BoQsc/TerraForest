# SPDX-License-Identifier: 0BSD
"""Compare packet selection in two completed log-only registry fixtures."""
import argparse
import hashlib
import json
from pathlib import Path
import re
from statistics import median

from retained_artifacts import Store, load_manifest

CASES = (
    ('sparse', 3, 1, 2048, 110), ('dense', 3, 1, 2048, 110), ('partitioned', 3, 4, 2048, 110),
    ('street1', 3, 4, 256, 110), ('street2', 3, 4, 512, 110), ('street4', 3, 4, 1024, 110),
    ('visitors', 16, 4, 512, 50),
)
PAIRS = 8
RUNTIME = 'addons/tf_runtime/bin/tf_runtime.windows.template_debug.x86_64.dll'


def console(folder):
    if (folder / 'console.log').is_file():
        return (folder / 'console.log').read_bytes()
    manifest = load_manifest(folder / 'homestead.archive.json')
    if (Path(manifest['source_root']).resolve() != folder.resolve()
            or manifest['provenance']['run_sha256'] != hashlib.sha256((folder / 'run.json').read_bytes()).hexdigest()):
        raise ValueError('Archived log ownership differs')
    entry = next(row for row in manifest['files'] if row['path'] == 'console.log')
    store = Store(Path(__file__).resolve().parents[1] / 'reports/retained_artifacts/chunks')
    data = b''.join(store.get(key) for key in entry['chunks'])
    if len(data) != entry['bytes'] or hashlib.sha256(data).hexdigest() != entry['sha256']:
        raise ValueError('Archived log is incomplete')
    return data


def measurements(lines, trial):
    rows = [json.loads(line.removeprefix('INTEREST_CASE ')) for line in lines if line.startswith('INTEREST_CASE ')]
    totals = [line for line in lines if line.startswith('INTEREST_OK ')]
    if len(rows) != len(CASES) or len(totals) != 1 or any(line.startswith('INTEREST_MISMATCH') for line in lines):
        raise ValueError('Missing, duplicate or divergent experiment')
    packets = payload = visits = 0
    for (spec, size, candidates, windows), expected in zip(rows, CASES):
        name, peers, families, records, rounds = expected
        if tuple(spec) != expected or len(windows) != PAIRS:
            raise ValueError('Missing window or incorrect workload')
        calls = peers * families * rounds
        if (type(size) is not int or size % 56 or not 0 < size <= calls * 1120
                or type(candidates) is not int or not 0 < candidates <= peers * rounds * records):
            raise ValueError('Invalid delivery or visit count')
        if name in ('sparse', 'dense', 'partitioned'):
            relevant = 1 if name == 'sparse' else records
            if size != peers*relevant*56 or candidates != peers*rounds*relevant:
                raise ValueError('Unexpected stationary coverage')
        packets += calls * (PAIRS + 1)
        payload += size * (PAIRS + 1)
        visits += candidates
        for pair in windows:
            if len(pair) != 2:
                raise ValueError('Incomplete pair')
            for sample in pair:
                total, p95, p99, peak, first, final_six = sample
                if (any(type(value) is not int or value < 0 for value in sample)
                        or not p95 <= p99 <= peak <= total <= rounds * peak
                        or first > peak or final_six > 6 * peak or first + final_six > total):
                    raise ValueError('Inconsistent round times')
    expected = (f'INTEREST_OK failures=0 trial={str(trial).lower()} packets={packets} '
                f'bytes={payload} visits_per_suite={visits}')
    if totals != [expected]:
        raise ValueError('Delivery totals or mode differ')
    return rows, dict(comparisons=packets, payload_bytes=payload, candidates_per_suite=visits)


def publications(lines, trial):
    counts = ((1, 4), (3, 4), (3, 16), (3, 32), (16, 4), (16, 16), (16, 32))
    cases = [(p, f, changing) for p, f in counts for changing in (False, True)]
    rows = [json.loads(line.removeprefix('PUBLICATION_CASE ')) for line in lines if line.startswith('PUBLICATION_CASE ')]
    totals = [line for line in lines if line.startswith('PUBLICATION_OK ')]
    if len(rows) != len(cases) or len(totals) != 1 or any(line.startswith('FAIL ') for line in lines):
        raise ValueError('Missing or divergent publication cases')
    calls = bodies = 0
    normalized = []
    for (spec, changing, delivered, pairs), (peers, families, active) in zip(rows, cases, strict=True):
        if (spec != [peers, families] or changing is not active or len(pairs) != PAIRS
                or type(delivered) is not int or not peers*families <= delivered <= peers*families*80):
            raise ValueError('Inconsistent publication coverage')
        for pair in pairs:
            if len(pair) != 2:
                raise ValueError('Incomplete publication pair')
            for sample in pair:
                total, p95, peak = sample
                if any(type(x) is not int or x < 0 for x in sample) or not p95 <= peak <= total <= 80*peak:
                    raise ValueError('Invalid publication timings')
        calls += peers * 80 * (PAIRS + 1)
        bodies += delivered * (PAIRS + 1)
        name = f'{peers}p{families}f_' + ('changing' if active else 'quiet')
        normalized.append(([name, peers, families, 80], delivered * 56, None, pairs))
    expected = f'PUBLICATION_OK failures=0 trial={str(trial).lower()} calls={calls} bodies={bodies}'
    if totals != [expected]:
        raise ValueError('Publication totals or mode differ')
    return normalized, dict(peer_views=calls, bodies=bodies)


def read(folder, trial, publication=False):
    receipt = json.loads((folder / 'run.json').read_bytes())
    command, result = receipt['command'], receipt['result']
    kind = 'publication' if publication else 'interest'
    if (not receipt['headless'] or receipt['packaged'] or receipt['persistent'] or '--headless' not in command
            or 'res://tests/game_session_transport.gd' not in command or f'--{kind}-lab' not in command
            or (f'--{kind}-trial' in command) != trial or not result['passed'] or result['diagnostics']
            or result['exit_code'] != 0 or result['timed_out'] or result['cancelled']):
        raise ValueError('Expected a clean headless registry check')
    native = {k.replace('\\', '/'): v for k, v in receipt['native_sha256'].items()}
    ids = dict(engine=receipt['engine_sha256'], fixture=receipt['test_sha256'], runtime=native[RUNTIME])
    if not all(re.fullmatch('[a-f0-9]{64}', value) for value in ids.values()):
        raise ValueError('Incomplete identities')
    parse = publications if publication else measurements
    rows, totals = parse(console(folder).decode('utf-8-sig').splitlines(), trial)
    return dict(ids=ids, rows=rows, totals=totals, peak=result['resources']['peak_private_commit_bytes'])

def paired(aa, ab):
    if aa['ids'] != ab['ids'] or aa['totals'] != ab['totals']:
        raise ValueError('Workload or binary mismatch')
    scenarios = {}
    for control, trial in zip(aa['rows'], ab['rows'], strict=True):
        if control[:3] != trial[:3]:
            raise ValueError('Per-scenario workload mismatch')
        spec, size, visits, pairs = trial
        n = spec[-1]
        spread = max([1] + [abs(a[0] - b[0])/n for a, b in control[3]])
        differences = [(a[0]-b[0])/n for a, b in pairs]
        delta = median(differences)
        wins = sum(d > 0 for d in differences)
        losses = sum(d < 0 for d in differences)
        verdict = 'inconclusive'
        if wins >= 7 and delta > spread:
            verdict = 'faster'
        elif losses >= 7 and -delta > spread:
            verdict = 'slower'
        metrics = {}
        fields = ('mean', 'p95', 'p99', 'maximum', 'first', 'last_six_mean')
        if visits is None:
            fields = ('mean', 'p95', 'maximum')
        for j, key in enumerate(fields):
            divisor = n if j == 0 else 6 if j == 5 else 1
            reduce = max if key == 'maximum' else median
            metrics[key] = [reduce(pair[side][j] / divisor for pair in pairs) for side in range(2)]
        scenarios[spec[0]] = dict(payload_bytes=size, candidates=visits, windows=PAIRS, wins=wins, losses=losses,
                                  paired_saving_us=delta, control_spread_us=spread, result=verdict,
                                  paired_range_us=[min(differences), max(differences)], round_us=metrics)
    return dict(scope='Synthetic registry work only. No transport, application, frame or capacity qualification.',
                ids=aa['ids'], totals=aa['totals'], process_peak_bytes=[aa['peak'], ab['peak']], scenarios=scenarios)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('control', type=Path)
    parser.add_argument('trial', type=Path)
    parser.add_argument('--publication', action='store_true', help='Compare the per-peer due-family batch')
    args = parser.parse_args()
    print(json.dumps(paired(read(args.control, False, args.publication),
                            read(args.trial, True, args.publication)), indent=2))
