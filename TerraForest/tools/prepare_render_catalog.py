# SPDX-License-Identifier: 0BSD
"""Normal render-bake preflight for owned test/device launches.

Call inside the launcher's existing runtime lease and admitted output lifecycle.
Before gameplay, reuse64MiB of phase work and at most128KiB of report margin.
The existing compiler owns current/previous generated artifacts (32MiB each).
No authored source, personal userdata, world or export is written here.
"""
import hashlib
import json
import os
from pathlib import Path
import godot_process
import subprocess
import time

from resource_limits import ResourceMonitor

ROOT=Path(__file__).resolve().parents[1]
CATALOG=ROOT/'addons/structures/derived_render'

def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()

def signature(project=ROOT):
    catalog=project/CATALOG.relative_to(ROOT)
    receipt=catalog/'current.json';row=json.loads(receipt.read_text())
    artifact=(project/row['artifact'].removeprefix('res://')).resolve()
    if not artifact.is_relative_to(catalog.resolve()) or artifact.parent!=catalog.resolve() or not 0<artifact.stat().st_size<=32*1024**2:
        raise ValueError('Render catalog artifact leaves its bounded compiler owner')
    if sha(artifact)!=row['sha256']:raise ValueError('Render catalog payload changed')
    # The existing compiler discovers this closure; no asset/type list lives here.
    for name,expected in row['inputs'].items():
        if not name.startswith('res://'):raise ValueError('Unexpected render catalog input')
        path=(project/name[6:]).resolve()
        if not path.is_relative_to(ROOT.resolve()):raise ValueError('Render input leaves project')
        actual=sha(path) if path.is_file() else expected if expected in ('missing','not-imported') else None
        if actual!=expected:raise ValueError('Render catalog input changed: '+name)
    return dict(key=row['key'],receipt_sha256=sha(receipt),artifact=row['artifact'],sha256=row['sha256'],bytes=artifact.stat().st_size,inputs=len(row['inputs']))

def _run(engine,script,folder,scratch,arguments=(),*,project=ROOT):
    folder=Path(folder);scratch=Path(scratch);folder.mkdir(parents=True,exist_ok=True);scratch.mkdir(parents=True,exist_ok=True)
    environment=os.environ.copy();environment['APPDATA']=str(scratch)
    command=[str(engine),'--headless','--path',str(project),'--log-file',str(folder/'engine.log'),'--script',script]
    if arguments:command+=['--',*arguments]
    started=time.monotonic();reason='';last_sample=0
    with (folder/'console.log').open('w',encoding='utf-8') as output:
        process=godot_process.start(command,cwd=ROOT,env=environment,stdout=output,stderr=subprocess.STDOUT)
        monitor=ResourceMonitor(process.pid)
        try:
            while process.poll() is None:
                now=time.monotonic()
                if now-last_sample>=1:
                    monitor.sample();last_sample=now
                if monitor.report()['exceeded']:reason='Render preparation resource limit exceeded'
                elif now-started>180:reason='Render preparation exceeded its existing180s compiler watchdog'
                elif sum(p.stat().st_size for p in folder.iterdir() if p.is_file())>64*1024:reason='Render preparation log bound exceeded'
                if reason:process.kill();break
                time.sleep(.1)
        finally:
            if process.poll() is None:process.kill()
            process.wait();monitor.close()
    console=(folder/'console.log').read_text(encoding='utf-8',errors='replace')
    return dict(exit=process.returncode,seconds=time.monotonic()-started,error=reason,resources=monitor.report(),console_sha256=sha(folder/'console.log'),console=console)

def ensure(engine,folder,scratch,*,project=ROOT):
    result=_run(engine,'res://tools/ensure_render_bake.gd',folder,scratch,project=project)
    console=result.pop('console')
    if result['exit'] or result['error'] or 'RENDER_BAKE current=true' not in console or 'ERROR:' in console or 'SCRIPT ERROR' in console:
        raise RuntimeError('Normal render-catalog preflight failed; see '+str(Path(folder)/'console.log'))
    result['catalog']=signature(project);result['reused']='reused=true' in console
    return result
