# SPDX-License-Identifier: 0BSD
"""Admitted by check_game_session: bounded CPU/memory phases, no saved world."""
import json
import re
import statistics
import godot_process
import subprocess
import time

from check_workshop_variant import ROOT,ENGINE,put_compressed
from check_network_document import _barrier
from resource_limits import ResourceMonitor


def evaluate(phases):
    groups={};failure=None
    for kind in ('noise','idle','motor'):
        rows=[row for row in phases if row['kind']==kind];pairs=[]
        if len(rows)!=10:return dict(passed=False,reason='All five complete pairs required',phases=phases)
        for pair in range(5):
            a=next(row for row in rows if row['pair']==pair and not row['candidate'])
            b=next(row for row in rows if row['pair']==pair and row['candidate'])
            if min(a['cpu_ms'],b['cpu_ms'])<1000:failure='Inconclusive: fewer than64 Windows CPU ticks per phase'
            pairs.append(dict(pair=pair,ratio=b['cpu_ms']/max(.001,a['cpu_ms']),delta_ms=b['cpu_ms']-a['cpu_ms'],private_delta=b['private_bytes']-a['private_bytes']))
        ratio=statistics.median(p['ratio'] for p in pairs)
        passed=(ratio<=1.05 and not all(p['delta_ms']>15.625 for p in pairs) and statistics.median(p['private_delta'] for p in pairs)<=1024**2)
        if kind=='noise':
            passed=all(abs(p['ratio']-1)<=.05 for p in pairs)
            if not passed:failure='Inconclusive: control/control variability exceeds five percent'
        groups[kind]=dict(passed=passed,pairs=pairs,median_ratio=ratio,median_private_delta=statistics.median(p['private_delta'] for p in pairs))
    valid=all(row.get('ok') and row.get('nodes_unchanged') for row in phases)
    return dict(passed=not failure and valid and all(row['passed'] for row in groups.values()),reason=failure,groups=groups,phases=phases,
                scope='Warm fixed ground walking through actual native physics: absent/idle addon and legacy/shared motor. Full gameplay frame/bulk/latency gates remain separate.')


def run_cost(folder,scratch):
    command=[str(ENGINE),'--headless','--path',str(ROOT),'--log-file',str(scratch/'engine.log'),'--script',str(ROOT/'tests/game_session_cost.gd'),'--','--network-role=cost','--network-output='+scratch.as_posix()]
    phases=[];phase=1;begin=None;failure=None;start=time.monotonic()
    with (scratch/'console.log').open('w') as stream:
        process=godot_process.start(command,cwd=ROOT,stdout=stream,stderr=subprocess.STDOUT,creationflags=getattr(subprocess,'CREATE_NO_WINDOW',0))
        monitor=ResourceMonitor(process.pid)
        try:
            while process.poll() is None:
                monitor.sample()
                ready=scratch/f'phase_ready_{phase}.json';done=scratch/f'phase_done_{phase}.json'
                if begin is None and ready.is_file():
                    metadata=json.loads(ready.read_text());begin=monitor.process.sample()
                    _barrier(scratch/f'phase_go_{phase}.json',{'phase':phase})
                if begin is not None and done.is_file():
                    end=monitor.process.sample();result=json.loads(done.read_text())
                    row=dict(**metadata,**result,cpu_ms=(end['process_cpu_100ns']-begin['process_cpu_100ns'])/10000,private_bytes=end['private_commit_bytes'],wall_ms=(end['monotonic_s']-begin['monotonic_s'])*1000)
                    phases.append(row)
                    next_value={'phase':phase}
                    if metadata['kind']=='calibration':next_value.update(calibrated=row['cpu_ms']>=3000,iterations=metadata['iterations']*2)
                    _barrier(scratch/f'phase_next_{phase}.json',next_value);phase+=1;begin=None
                if time.monotonic()-start>240:failure='240-second bounded CPU qualification watchdog'
                if (scratch/'console.log').stat().st_size>256*1024:failure='Bounded cost log exhausted'
                if 'SCRIPT ERROR:' in (scratch/'console.log').read_text(errors='replace'):failure='Native cost driver/runtime error'
                if failure:process.kill();break
                time.sleep(.02)
        finally:
            if process.poll() is None:process.kill()
            process.wait();resources=monitor.report();monitor.close()
    content=(scratch/'console.log').read_text(errors='replace')
    diagnostics=sorted(set(re.findall(r'(?m)^\s*(?:SCRIPT ERROR:|ERROR:|FAIL\b|WARNING: .*leaked)[^\r\n]*',content)))
    evaluated=evaluate([row for row in phases if row['kind']!='calibration'])
    for name in ('console.log','engine.log'):
        if (scratch/name).exists():put_compressed(folder/(name+'.z'),(scratch/name).read_bytes())
    return dict(test='game_session_cost',passed=process.returncode==0 and not failure and not diagnostics and evaluated['passed'],assertions_passed=len(re.findall(r'(?m)^PASS\b',content)),failure=failure,diagnostics=diagnostics,seconds=time.monotonic()-start,paired_cost=evaluated,calibration=[row for row in phases if row['kind']=='calibration'],resources=resources)
