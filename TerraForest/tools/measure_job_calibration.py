# SPDX-License-Identifier: 0BSD
"""Measure the offline M2 calibration reader. No engine launch or simulation comparison."""
import gc
import platform
import time
import tracemalloc
from unittest.mock import patch

import analyze_engine_job_clock as engine
import engine_job_records as rec

BATCH = 256
ORDER = 'HH' + 'HF' + 'FH' + 'HF' + 'FH'


def decode(run, historical):
    return engine.trials(run['trace'], historical=historical), engine.injected(run, historical=historical)


def allocations(run, historical):
    """Count actual lookup unpackings and Reading constructions separately from timings."""
    raw, reading = rec.READ, rec.Reading

    class Lookups:
        size = raw.size
        decoded = 0
        objects = 0

        @classmethod
        def unpack_from(cls, data, offset):
            cls.decoded += 1
            return raw.unpack_from(data, offset)

        @classmethod
        def construct(cls, *args):
            cls.objects += 1
            return reading(*args)

    with patch.object(rec, 'READ', Lookups), patch.object(rec, 'Reading', Lookups.construct):
        expected = decode(run, historical)
    gc.collect()
    tracemalloc.start()
    try:
        result = decode(run, historical)
        current, peak = tracemalloc.get_traced_memory()
        live = len(tracemalloc.take_snapshot().traces)
    finally:
        tracemalloc.stop()
    engine.require(result == expected, 'Counting changed a scheduler result')
    known, pulses = result
    return dict(lookups=Lookups.decoded, lookup_bytes=Lookups.decoded*raw.size, readings=Lookups.objects,
                retained=current, blocks=live, peak=peak,
                known=[s['count'] for k in known for s in k['states']],
                pulses=[[p['states'][k] for k in ('count', 'hits', 'passed')] for p in pulses])


def measure(run):
    """Two warm historical baselines and four order-balanced pairs, on the same decoded trace."""
    expected = {key: decode(run, key == 'H') for key in 'HF'}
    a, b = expected['H'], expected['F']
    engine.require(a[0] == b[0] and len(a[0]) == len(a[1]) == len(b[1]) == 3
                   and all({k:v for k,v in x.items() if k not in ('states','passed')} ==
                           {k:v for k,v in y.items() if k not in ('states','passed')}
                           for x,y in zip(a[1],b[1],strict=True)), 'Changed workload')
    batches = []
    for key in ORDER:
        historical = key == 'H'
        for _ in range(3):
            decode(run, historical)
        gc.collect()
        begin = time.perf_counter_ns()
        start = time.thread_time_ns()
        for _ in range(BATCH):
            actual = decode(run, historical)
        cpu = time.thread_time_ns()-start
        elapsed = time.perf_counter_ns()-begin
        engine.require(actual == expected[key] and min(cpu, elapsed) > 0, 'Unstable offline reader')
        batches.append([key, cpu, elapsed])
    return dict(id=run['id'], batch=BATCH, python=platform.python_version(), times=batches,
                allocations={key:allocations(run,key == 'H') for key in 'HF'})


def validate(result, run):
    engine.require(result['batch'] == BATCH and result['id'] == run['id'] and
                   ''.join(v[0] for v in result['times']) == ORDER and
                   all(min(cpu, elapsed) > 0 for _,cpu,elapsed in result['times']), 'Missing reader timings')
    for key in 'HF':
        counts = result['allocations'][key]
        known, pulses = decode(run, key == 'H')
        engine.require(counts['lookups']*rec.READ.size == counts['lookup_bytes'] > 0 and
                       counts['peak'] >= counts['retained'] > 0 and counts['blocks'] > 0 and
                       counts['readings'] == (counts['lookups'] if key == 'H' else 0) and
                       counts['known'] == [s['count'] for k in known for s in k['states']] and
                       counts['pulses'] == [[p['states'][k] for k in ('count','hits','passed')] for p in pulses],
                       'Changed benchmark outcomes or allocations')
