# SPDX-License-Identifier: 0BSD
"""TerraForest performance lab. No polling, profiling or setup in normal play."""
import argparse
import ctypes as c
import hashlib
from html import escape
import json
import math
import os
from pathlib import Path
import re
from statistics import median, fmean
import sys
import threading
import time

import run_walking_lab as walking
from analyze_walking_performance import BUDGET_MS, DESIGN_MS, HEADROOM_MS, read_run, distribution

CHECKS = walking.ROOT / 'reports/checks'
LAYERS = 'terrain,water,forest,cover,buildings,entities,other,lighting,shadows'.split(',')
MODES = {
    'frames': ['--sprint-jump', '--diagnostic'],
    'capacity': ['--sprint-jump'],
    'layers': ['--sprint-jump', '--diagnostic'],
    'streaming': ['--look-around', '--diagnostic'],
    'entities': ['--sprint-jump', '--actor-body-profile', '--callback-profile', '--diagnostic'],
    'destruction': ['--actions', '--diagnostic'],
}
VARIANTS = {'default': [], 'props': ['--all-model-individuals', '--all-model-draw-control'],
            'shadows': ['--model-shadow-batches', '--model-shadow-control']}
STAMP = re.compile(r'\d{8}T\d{6,12}Z')
VERSION = 1


def fingerprint(obj):
    return hashlib.sha256(json.dumps(obj, sort_keys=True).encode()).hexdigest()


class ClockSamples:
    """Optional one-Hz NVML readings. Only monitor a single unambiguous NVIDIA adapter."""
    def __init__(self, process, folder):
        self.start_unix = time.time()
        self.start = time.monotonic()
        self.stop = threading.Event()
        self.samples = []
        self.worker = threading.Thread(target=self.sample, daemon=True)
        self.worker.start()

    def sample(self):
        if sys.platform != 'win32':
            return
        try:
            nv = c.WinDLL(str(Path(os.environ['SystemRoot'])/'System32/nvml.dll'))
            if nv.nvmlInit_v2():
                return
            try:
                gpu, count = c.c_void_p(), c.c_uint()
                if nv.nvmlDeviceGetCount_v2(c.byref(count)) or count.value != 1:
                    return
                if nv.nvmlDeviceGetHandleByIndex_v2(0, c.byref(gpu)):
                    return
                clock, watts, temp = c.c_uint(), c.c_uint(), c.c_uint()
                for _ in range(360):
                    if nv.nvmlDeviceGetClockInfo(gpu, 0, c.byref(clock)):
                        return
                    power = None if nv.nvmlDeviceGetPowerUsage(gpu, c.byref(watts)) else round(watts.value/1000, 1)
                    heat = None if nv.nvmlDeviceGetTemperature(gpu, 0, c.byref(temp)) else temp.value
                    self.samples.append([round(1000*(time.monotonic()-self.start)), clock.value, power, heat])
                    if self.stop.wait(1):
                        return
            finally:
                nv.nvmlShutdown()
        except (AttributeError, OSError, KeyError):
            return  # Driver telemetry is optional.

    def close(self):
        self.stop.set()
        self.worker.join(timeout=2)
        return {'observer_unix_s': self.start_unix, 'columns': ['elapsed_ms', 'MHz', 'W', 'C'],
                'samples': list(self.samples)}


def conditions(record, meta, duration_ms):
    if 'NVIDIA' not in meta['presentation']['adapter'].upper():
        return {}
    samples = (record['result'].get('process_observer') or {}).get('samples', [])
    start = meta['start_ticks_us']/1000
    # Leave a margin for the small difference between process spawn and Godot ticks.
    route = [s for s in samples if start+1000 <= s[0] <= start+duration_ms-1000]
    values = {}
    for index, key in enumerate(('MHz', 'W', 'C'), 1):
        data = [s[index] for s in route if s[index] is not None]
        if len(data) >= duration_ms/2000:
            values[key] = [min(data), median(data), max(data)]
    return values


def route_cpu(record, meta, duration_ms):
    """Use only complete resource intervals inside the route, excluding loading and teardown."""
    result = record['result']
    start = result.get('engine_started_unix_s')
    processors = meta['presentation'].get('logical_processors', 0)
    if start is None or processors <= 0:
        return None
    start += meta['start_ticks_us']/1e6
    elapsed = cpu_ms = 0.
    for row in result.get('resources', {}).get('sample_intervals', []):
        seconds = row.get('interval_s', 0)
        end = row['utc_start_s']-start
        if seconds > 0 and seconds <= end <= duration_ms/1000 and row.get('process_cpu_ms') is not None:
            elapsed += seconds
            cpu_ms += row['process_cpu_ms']
    if elapsed < duration_ms/2000 or not elapsed:
        return None
    return dict(percent=cpu_ms/(10*elapsed*processors), sampled_s=elapsed)


def group(rows):
    frame = [r['frame_ms'] for r in rows]
    return dict(n=len(frame), fps=1000/fmean(frame), p99=distribution(frame)['p99'],
                late=sum(t > BUDGET_MS for t in frame),
                **{k: fmean(values) if (values := [r[k] for r in rows if r[k]>=0]) else None for k in (
                    'before_process_ms', 'process_to_draw_ms', 'draw_ms', 'physics_callbacks_ms',
                    'process_callbacks_ms', 'after_process_ms', 'gpu_delayed_ms', 'render_cpu_delayed_ms',
                    'cover_ms', 'forest_ms', 'zombies_residency_ms', 'terrain_queued', 'draw_calls',
                    'primitives', 'physics_steps', 'recorder_us')})


def summarize(rows, phases):
    frame = [r['frame_ms'] for r in rows]
    windows = [sum(frame[i:i+60]) for i in range(len(rows)-59)]
    worst = max(windows)
    groups = {'All frames': group(rows)}
    for phase in phases:
        sample = rows[phase['first']:phase['end']]
        if sample:
            groups[phase['label']] = group(sample)
    bands = {}
    for r in rows:
        distance = math.hypot(r['x']-rows[0]['x'], r['z']-rows[0]['z'])
        band = 0 if distance < 20 else 1 if distance < 40 else 2
        steps = min(2, int(r['physics_steps']))
        bands.setdefault((band, steps), []).append(r)
    for (band, steps), sample in sorted(bands.items()):
        name = ('0–20 m', '20–40 m', '40+ m')[band]
        if steps>=0:
            name += ' · '+('0','1','2+')[steps]+' physics'
        groups[name] = group(sample)
    groups['Slowest 60'] = group(rows[windows.index(worst):windows.index(worst)+60])
    if any(t > BUDGET_MS for t in frame):
        groups['Over budget'] = group([r for r in rows if r['frame_ms'] > BUDGET_MS])
    return dict(cadence=distribution(frame), fps=1000/fmean(frame), slow60=60000/worst,
                worst_start=windows.index(worst), count=len(frame),
                over61=sum(t>BUDGET_MS for t in frame), over60=sum(t>1000/60 for t in frame),
                over90=sum(t>1000/90 for t in frame), over120=sum(t>1000/120 for t in frame),
                over100=sum(t>DESIGN_MS for t in frame),
                headroom_misses=sum(t>HEADROOM_MS for t in frame)), groups


def layer_results(controls, layers, clocks=()):
    output, errors = [], []
    for pose in ('departure', 'turn'):
        prefix = 'lab/'+pose+'/'
        captures = [item for item in controls if item['owner'].startswith(prefix)]
        order = ['full', 'empty', *layers]
        if [item['owner'][len(prefix):] for item in captures] != order+order[::-1]+['check']:
            errors.append(pose+' · missing or reordered capture')
            continue
        check = captures.pop()
        if not check['restored'] or check['difference']['max'] != 0 or check['repeat']['max'] != 0:
            errors.append(pose+' · original scene or pixels did not return exactly')
        for key in ('draw_calls', 'primitives'):
            if median(captures[0][key]) != median(captures[-1][key]):
                errors.append(pose+' · restored '+key+' changed')
        previous = None
        previous_clocks = []
        for i, stage in enumerate(order):
            pair = (captures[i], captures[-1-i])
            keys = ('frame_ms', 'gpu_ms', 'render_cpu_ms', 'draw_calls', 'primitives')
            if any(len(window[key]) != 64 for window in pair for key in keys):
                errors.append(pose+' · incomplete timing window')
                break
            values = [fmean(median(w[k]) for w in pair) for k in keys]
            drift = abs(median(pair[0]['frame_ms'])-median(pair[1]['frame_ms']))
            # Nearest one-Hz readings, not a per-frame GPU frequency counter.
            speeds = []
            for window in pair:
                if clocks and window.get('window_us'):
                    midpoint = fmean(window['window_us'])/1000
                    t, speed, *_ = min(clocks, key=lambda row: abs(midpoint-row[0]))
                    if abs(t-midpoint)<=750:
                        speeds.append(speed)
            comparable = previous_clocks+speeds
            stable = len(comparable)==4 and min(comparable)>0 and max(comparable)<=1.10*min(comparable)
            delta = values[0]-previous if i>1 and stable else None
            output.append([pose+' · '+stage, *values, delta, drift, check['groups'].get(stage),
                           ' / '.join(map(str,speeds)) or None])
            previous = values[0]
            previous_clocks = speeds
    return output, errors


def pixel_results(controls, variant):
    if variant == 'default':
        return [], []
    name = 'full_model_pixels' if variant == 'props' else 'model_shadow_pixels'
    samples = [v for v in controls if v['owner']==name]
    result = [[v.get('view', 'fixed'), v['candidate']['max'], v['repeat']['max']] for v in samples]
    if len(result) != (1 if variant == 'props' else 2) or any(row[1] or row[2] for row in result):
        return result, ['Visual control missing or different from the original pixels']
    return result, []


def history(root, stamp=None):
    if stamp and not STAMP.fullmatch(stamp):
        raise ValueError('Specify a receipt timestamp from --history')
    files = [root/stamp/'run.json'] if stamp else sorted(root.glob('*/walking_analysis.json'), reverse=True)
    for path in files:
        try:
            data = json.loads(path.with_name('run.json').read_text(encoding='utf-8'))
            entry = data.get('performance_lab')
            if entry and entry.get('schema') == VERSION:
                yield entry
        except (OSError, ValueError):
            continue


def compare(current, previous):
    if not previous:
        return 'No matched reference', False
    if not previous['valid'] or not current['valid'] or previous['key'] != current['key']:
        return 'Incompatible route, build settings or invalid receipt', False
    clocks = [x['conditions'].get('MHz') for x in (current, previous)]
    if not all(clocks):
        return 'Clock data unavailable · comparison withheld', False
    a, b = clocks
    if min(a[0], b[0]) <= 0 or max(a[2]/a[0], b[2]/b[0], a[1]/b[1], b[1]/a[1]) > 1.10:
        return 'GPU clock mismatch or instability · comparison withheld', False
    x, y = current['metrics'], previous['metrics']
    bad = x['slow60'] < .95*y['slow60'] or any(
        x['cadence'][k] > 1.05*y['cadence'][k] for k in ('p95', 'p99'))
    delta = x['fps']-y['fps']
    label = 'Regression signal' if bad else 'Single comparison'
    return (f"{label} vs {previous['stamp']} · {delta:+.2f} FPS · "
            f"slowest 60 {x['slow60']-y['slow60']:+.2f} FPS · "
            f"p99 {x['cadence']['p99']-y['cadence']['p99']:+.2f} ms"), bad


def fmt(value):
    if value is None:
        return '—'
    if isinstance(value, float):
        return f'{value:,.2f}'
    return escape(str(value))


def table(headers, data):
    return ('<div class="scroll"><table><thead><tr>'+
            ''.join('<th>'+escape(h)+'</th>' for h in headers)+'</tr></thead><tbody>'+
            ''.join('<tr>'+''.join('<td>'+fmt(v)+'</td>' for v in row)+'</tr>' for row in data)+
            '</tbody></table></div>')


def chart(rows):
    step = math.ceil(len(rows)/178)
    peak = max(25, max(r['frame_ms'] for r in rows))
    scale = 136/peak
    svg = '<svg viewBox="0 0 908 164" role="img" aria-label="Peak frame time across the route">'
    for i in range(0, len(rows), step):
        worst = max(rows[i:i+step], key=lambda r:r['frame_ms'])
        t = worst['frame_ms']
        h = t*scale
        color = ('#dd5929' if t > BUDGET_MS else '#9965bc' if t > HEADROOM_MS
                 else '#367caf' if t > DESIGN_MS else '#11887a')
        svg += (f'<rect x="{890*i/len(rows):.2f}" y="{144-h:.2f}" width="4" height="{h:.2f}" fill="{color}">'
                f'<title>Frame {int(worst["frame"])} · {worst["end_us"]/1e6:.2f} s · {t:.2f} ms</title></rect>')
    y = 144-BUDGET_MS*scale
    return (svg+f'<path d="M0 {y:.2f}H895" stroke="#1b3043" stroke-dasharray="4 3"/>'
            f'<text x="0" y="160">0 s</text><text x="840" y="160">{rows[-1]["end_us"]/1e6:.1f} s</text></svg>')


def report(summary, meta, rows, groups, layers, pixels, resources):
    title = 'TerraForest / Performance lab'
    html = '''<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>TerraForest · Performance lab</title><style>
*{box-sizing:border-box}body{background:#edf1f0;color:#163242;margin:0;font:15px/1.5 system-ui;font-variant-numeric:tabular-nums}
main{max-width:1180px;margin:auto;padding:3vw}header{background:#103642;color:#fff;padding:24px;border-radius:12px}
h1{font-size:clamp(23px,3vw,34px);line-height:1.2;margin:.4em 0}small{color:#92e5cc;letter-spacing:.1em}section,details{margin-top:16px;background:white;border-radius:12px;padding:20px}
summary{cursor:pointer}h2,summary{font-size:18px;font-weight:650;margin:0}p{margin:.65em 0 0}
.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:16px}
strong{font-size:25px;display:block}svg{width:100%;margin-top:8px;font-size:12px}
.scroll{overflow:auto}table{width:100%;border-collapse:collapse;font-size:13px;margin:12px 0}
td,th{white-space:nowrap;padding:7px;text-align:right;border-bottom:1px solid #e6edee}
td:first-child,th:first-child{position:sticky;left:0;background:#f5f8f7;text-align:left}th{color:#426576}
tr:hover{background:#e8f8f2}a{color:#087065}.alert{color:#a73515}code{overflow-wrap:anywhere}
</style><main><header>'''
    html += (f'<small>{title.upper()}</small><h1>{fmt(summary["status"])}</h1>'
             f'{fmt(summary["mode"])} / {fmt(summary["variant"])} · {fmt(summary["pacing"])} · '
             f'{fmt(summary["stamp"])} · {fmt(summary["revision"][:10])} · source {fmt(summary["source"][:12])}</header>')
    if summary['errors']:
        html += '<section class="alert">'+('<br>'.join(fmt(e) for e in summary['errors'][:8]))+'</section>'
    if not rows:
        return html+'<section>See <a href="run.json">the launch receipt</a> for details.</section></main></html>'
    m = summary['metrics']
    p = meta['presentation']
    cards = [('Mean FPS', m['fps']), ('Slowest 60 · FPS', m['slow60']), ('p95 · ms', m['cadence']['p95']),
             ('p99 · ms', m['cadence']['p99']), ('Worst · ms', m['cadence']['max']),
             ('Over 16.39 ms', f'{m["over61"]:,} / {m["count"]:,}')]
    html += '<section class="grid">'+''.join(f'<div>{k}<strong>{fmt(v)}</strong></div>' for k,v in cards)+'</section>'
    html += (f'<section><h2>{fmt(meta["slot"])} · {meta["travelled_m"]:.0f} m · {meta["jump_presses"]} jump inputs</h2>'
             f'<p>{fmt(meta["route"])}</p>{chart(rows)}<p>Peak per interval · green ≤ 10 ms · '
             'blue over 10 ms · purple over reserve · orange over the 61 FPS deadline. '
             f'{m["over60"]} over 16.67 ms · {m["headroom_misses"]} over 13.11 ms. All frames count. '
             'Engine post-draw intervals measure throughput. Physical scanout and input latency are separate.</p>'
             f'<p><b>{fmt(summary["comparison"])}</b></p></section>')
    cpu = summary.get('route_cpu')
    if cpu:
        html += (f'<section>Game CPU · {cpu["percent"]:.1f}% of total logical processor capacity '
                 f'over {cpu["sampled_s"]:.1f} s of complete route samples.</section>')
    if meta['pacing'] == 'uncapped':
        html += ('<section><h2>Uncapped throughput</h2>'
                 + table(['Target', 'Frame budget', 'Frames within budget', 'Frames over budget'],
                         [[f'{hz} FPS', f'{1000/hz:.2f} ms', m['count']-m[f'over{hz}'], m[f'over{hz}']]
                          for hz in (61, 90, 100, 120)]) + '</section>')
    def grouped(keys, titles):
        return table(['Segment', 'Frames', *titles], [[k,v['n'],*[v[key] for key in keys]] for k,v in groups.items()])
    html += ('<details open><summary>Movement and frame boundaries</summary>'
             '<p>Three adjacent wall-clock intervals in ms. Render CPU and GPU readings arrive later and overlap these intervals. '
             'Distance bands use horizontal travel from the start. Physics steps can be a consequence of a slow frame.</p>')
    html += grouped(['fps','p99','late','before_process_ms','process_to_draw_ms','draw_ms','render_cpu_delayed_ms','gpu_delayed_ms'],
                    ['FPS','p99 ms','Late','Pre-process','To draw','Draw','Render CPU*','GPU*'])+'</details>'
    html += '<details><summary>Streaming, simulation and submission</summary><p>Means per frame. Nested timers overlap. A dash indicates missing probes.</p>'
    html += grouped(['physics_callbacks_ms','process_callbacks_ms','after_process_ms','cover_ms','forest_ms','zombies_residency_ms','terrain_queued','draw_calls','primitives'],
                    ['Physics ms','Process ms','After ms','Cover ms','Forest ms','Entities ms','Terrain queue','Draw calls','Primitives'])+'</details>'
    slow = sorted(rows,key=lambda r:-r['frame_ms'])[:12]
    html += '<details><summary>Slowest frames and main-thread cycles</summary><p>Low cycle counts during a long interval can indicate descheduling or waiting. These counters alone cannot identify a fence.</p>'
    def cycles(*parts):
        return sum(parts)/1e6 if min(parts)>=0 else None
    html += table(['Frame','s','Total ms','Pre ms','To draw ms','Draw ms','Pre Mcycles','To draw Mcycles','Draw Mcycles','Steps','Draw calls'],
                  [[int(r['frame']),r['end_us']/1e6,r['frame_ms'],r['before_process_ms'],r['process_to_draw_ms'],r['draw_ms'],
                    cycles(r['before_process_cycles']),cycles(r['process_cycles'],r['after_process_cycles']),cycles(r['draw_cycles']),
                    *[int(r[k]) if r[k]>=0 else None for k in ('physics_steps','draw_calls')]] for r in slow])+'</details>'
    if layers:
        html += ('<details open><summary>Frozen scene · cumulative visibility</summary><p>Full scene reference, camera mask zero, then groups added in order. '
                 'The sky, UI and simulation state remain. Each row averages two 64-frame medians in opposite orders after 32 warm-up frames. '
                 'Δ compares adjacent stages only when the four nearby GPU readings agree within 10%. '
                 'Spread is the forward/reverse difference. Costs interact and depend on order.</p>')
        html += table(['View · step','Frame ms','GPU ms','Render CPU ms','Calls','Primitives','Δ ms','Spread ms','Nodes','Approx MHz'],layers)
        checks = [v for v in meta['barrel_render_controls'] if v['owner'].endswith('/check')]
        html += table(['View','Camera','Flags restored','Repeat max','Restore max','Restore RMS'],
                      [[v['owner'].split('/')[1],v['camera'],v['restored'],v.get('repeat',{}).get('max'),
                        v['difference']['max'],v['difference']['root_mean_squared']] for v in checks])+'</details>'
    if pixels:
        html += '<section><h2>Matched view differences</h2>'+table(['View','Candidate max','Repeat max'],pixels)+'</section>'
    html += (f'<section><h2>Conditions</h2><p>{fmt(p.get("processor"))} · {fmt(p["adapter"])} · {fmt(p["renderer"])} · '
             f'{fmt(p["viewport"])} · scale {fmt(p["render_scale"])} · Godot {fmt(p["engine"]["string"])}</p>')
    values = summary['conditions']
    if values:
        html += table(['Approximate route','Minimum','Median','Maximum'],[[k,*v] for k,v in values.items()])
    else:
        html += '<p>Clock telemetry unavailable or intentionally off.</p>'
    for key,label in (('peak_private_commit_bytes','Private'),('peak_working_set_bytes','Resident'),('peak_dedicated_gpu_bytes','Dedicated GPU')):
        if resources.get(key) is not None:
            html += f'{label} {resources[key]/2**20:.0f} MiB peak · '
    html += (f'Probe {groups["All frames"]["recorder_us"]:.2f} µs mean per frame.'
             '<p><a href="run.json">Run receipt</a> · <a href="walking_analysis.json">Frame analysis</a></p>'
             '<p>Diagnostic gains require paired repeats and visual checks. Capacity requires the lightweight uncapped route.</p></section>')
    return html+'</main></html>'


def match_key(record, meta, config):
    # Gameplay source revisions are the comparison variable. The measurement tools,
    # scenario and runtime must be the same, including actual viewport and quality.
    p = meta['presentation']
    return fingerprint([config, record['engine_sha256'], record['test_sha256'], record['tool_sha256'],
                        meta['save_sha256'], meta['route'], meta['start'], meta['route_start'], meta['pacing'],
                        [v['label'] for v in meta['phases']], meta['requested_seconds'],
                        {k:v for k,v in p.items() if k != 'scope'}])


class Lab:
    reserve = 512*1024
    exit_code = 1
    output = None

    def __init__(self, args):
        self.args = args
        self.observe = None if args.mode == 'capacity' else ClockSamples

    def arguments(self):
        extra = ['--performance-lab']
        if self.args.layers:
            extra.append('--lab-layers='+','.join(self.args.layers))
        return extra

    def identity(self):
        return dict(mode=self.args.mode, layers=self.args.layers, variant=self.args.variant,
                    probe_sha256=walking.digest(Path(__file__)))

    def finish(self, folder, record, result):
        errors = list(result.get('errors', []))
        if not result['valid'] or not result.get('engine_check_passed'):
            errors.append('Capture or engine validation failed. See run.json.')
        if record['jobs_after'] or not record['source_unchanged'] or self.identity()!=record['lab']:
            errors.append('Concurrent jobs or changed sources')
        s = dict(schema=VERSION, stamp=folder.name, revision=record['revision'],
                 source=record['source_identity_sha256'], mode=self.args.mode, variant=self.args.variant,
                 pacing=self.args.pacing, errors=errors, comparison='No valid comparison', valid=False)
        meta, rows, groups, layers, pixels = {}, [], {}, [], []
        bad = False
        if result.get('frames', 0) >= 60:
            meta, data = read_run(folder)
            rows = [dict(zip(meta['columns'], row)) for row in data]
            s['metrics'], groups = summarize(rows, meta['phases'])
            s['conditions'] = conditions(record, meta, rows[-1]['end_us']/1000)
            s['route_cpu'] = route_cpu(record, meta, rows[-1]['end_us']/1000)
            s['key'] = match_key(record, meta, record['lab'])
            s['save_sha256'] = meta['save_sha256']
            if self.args.layers:
                clocks = (record['result'].get('process_observer') or {}).get('samples', []) if s['conditions'] else []
                layers, failed = layer_results(meta['barrel_render_controls'], self.args.layers, clocks)
                errors.extend(failed)
            pixels, failed = pixel_results(meta['barrel_render_controls'], self.args.variant)
            errors.extend(failed)
            s['valid'] = not errors
            previous = next((v for v in history(CHECKS, self.args.compare)
                             if self.args.compare or (v['valid'] and v['key']==s['key'])), None)
            s['comparison'], bad = compare(s, previous)
            if self.args.compare and (not previous or not s['comparison'].startswith(('Single comparison vs ', 'Regression signal vs '))):
                errors.append('Requested receipt comparison is unavailable or incompatible')
        if errors or not s['valid']:
            s['status'] = 'Validation failed'
        elif bad:
            s['status'] = 'Regression signal'
        elif result['capacity_qualification_pass'] and self.args.mode=='capacity':
            s['status'] = ('61 FPS reserve passed · 100 FPS design budget missed'
                           if s['metrics']['over100'] else '100 FPS design budget passed')
            self.exit_code = 0
        else:
            s['status'] = ('61 FPS budget missed' if s['metrics']['over61'] else
                           'Headroom missed' if s['metrics']['headroom_misses'] else 'Diagnostic only')
            self.exit_code = 2
        s['regression_signal'] = bad
        payload = report(s, meta, rows, groups, layers, pixels, record['result'].get('resources', {})).encode()
        if len(payload)>192*1024 or len(json.dumps(s))>48*1024:
            raise RuntimeError('Performance summary exceeds its reserved size')
        record['performance_lab'] = s
        self.output = folder/'performance_lab.html'
        self.output.write_bytes(payload)
        print(s['status'], s['comparison'], self.output, flush=True)


def wait_for_game(pid):
    if not pid:
        return
    if sys.platform != 'win32' or pid < 1:
        raise ValueError('The in-game launcher needs a Windows game process')
    kernel = c.WinDLL('kernel32', use_last_error=True)
    kernel.OpenProcess.restype = c.c_void_p
    handle = kernel.OpenProcess(0x100000, False, pid)  # SYNCHRONIZE only
    if not handle:
        error = c.get_last_error()
        if error == 87:  # Parent already exited.
            return
        raise c.WinError(error)
    try:
        if kernel.WaitForSingleObject(c.c_void_p(handle), 300000) != 0:
            raise RuntimeError('The game has not finished shutting down. No capture started.')
    finally:
        kernel.CloseHandle(c.c_void_p(handle))


def options(argv):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--mode', choices=[*MODES, 'multiplayer'], default='frames')
    parser.add_argument('--variant', choices=VARIANTS, default='default')
    parser.add_argument('--pacing', choices=['uncapped', 'cap61', 'gameplay'], default='uncapped')
    parser.add_argument('--layers', help='Ordered subset of '+','.join(LAYERS))
    parser.add_argument('--source', help='Saved world identifier. Local multiplayer uses its owned fixture.')
    parser.add_argument('--godot')
    parser.add_argument('--history', action='store_true', help='List past local reports, including archived captures')
    parser.add_argument('--compare', help='Reference receipt timestamp from --history')
    parser.add_argument('--after-pid', type=int, help=argparse.SUPPRESS)
    parser.add_argument('--open', action='store_true', help='Open the local report after the game exits')
    args = parser.parse_args(argv)
    if args.history:
        return args
    if args.mode != 'multiplayer' and not re.fullmatch(r'[A-Za-z_][A-Za-z_0-9]*',args.source or ''):
        parser.error('Supply --source with a saved world identifier')
    if args.mode in ('multiplayer','capacity') and (args.variant!='default' or args.pacing!='uncapped'):
        parser.error('This scenario measures its own fixed defaults')
    if args.compare and (args.mode=='multiplayer' or not STAMP.fullmatch(args.compare)):
        parser.error('Specify a local lab comparison timestamp')
    if args.layers is not None and args.mode!='layers':
        parser.error('--layers requires --mode layers')
    if args.variant!='default' and args.mode!='frames':
        parser.error('Use --mode frames for renderer comparisons')
    if args.mode=='layers':
        args.layers = args.layers.split(',') if args.layers is not None else LAYERS
        if (len(set(args.layers))!=len(args.layers) or set(args.layers)-set(LAYERS) or
                ('shadows' in args.layers and 'lighting' not in args.layers[:args.layers.index('shadows')])):
            parser.error('Use unique known layers. Lighting must precede shadows.')
    return args


def run(args):
    if args.history:
        for entry in history(CHECKS):
            m = entry.get('metrics', {})
            print(entry['stamp'], entry['revision'][:10], entry['source'][:10], entry['mode'],
                  entry['variant'], entry['pacing'], fmt(m.get('fps')), 'FPS', entry['status'])
        return 0
    wait_for_game(args.after_pid)
    if args.mode=='multiplayer':
        import run_coop_session as coop
        root = coop.BASE/'s06_moving_views'
        before = set(root.glob('*/run.json'))
        code = coop.execute(profile_session=True, moving_views=True, walk_trace=True, lab_pair=True)
        new = set(root.glob('*/run.json'))-before
        if len(new)!=1:
            raise RuntimeError('No unique multiplayer receipt. Review the co-op runner.')
        output = next(iter(new)).parent
        print('Local pair only', output)
    else:
        lab = Lab(args)
        cli = ['--source', args.source, '--start', 'saved', '--seconds', '30', '--pacing', args.pacing,
               *MODES[args.mode], *VARIANTS[args.variant]]
        if args.godot:
            cli.extend(['--godot', args.godot])
        code = walking.main(cli, lab=lab)
        output = lab.output
    if args.open and output:
        os.startfile(str(output))
    return code


def main(argv=None):
    args = options(argv)
    try:
        return run(args)
    except Exception as exc:
        message = str(exc)[:900]
        print(message, file=sys.stderr)
        if args.open and sys.platform=='win32':
            c.windll.user32.MessageBoxW(None, message, 'TerraForest performance lab', 0x10)
        return 1


if __name__ == '__main__':
    raise SystemExit(main())
