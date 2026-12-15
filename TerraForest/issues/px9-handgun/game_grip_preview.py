# SPDX-License-Identifier: 0BSD
"""Actual-world static grip comparison. 768 KiB reports, no saves or exports.

Receipt-owned captures stay pinned for this requested comparison and then use
verified cold retention. Runtime assets and animation libraries are read-only.
"""
from pathlib import Path
import hashlib
import json
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
NORMAL = '--normal-gameplay' in sys.argv
RETRY = '--retry' in sys.argv or NORMAL
OUT = ROOT/('reports/px9_grip_review/gameplay_formation02'+('_normal' if NORMAL else '_retry' if RETRY else ''))
POSE_DATA = ROOT/'reports/px9_grip_review/gameplay_formation02/poses.json'
SOURCE = ROOT/'addons/characters/runtime/px9/source'
POSE = ROOT/'reports/px9_grip_review/sections_formation02/pose.json'

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def export_pose():
    import bpy
    from mathutils import Matrix
    sys.path.insert(0, str(SOURCE))
    import author_px9_first_person as author
    scene, human, item, solver, _ = author.setup()
    author.pose_idle(human, item, solver)
    conversion = Matrix(((1,0,0,0),(0,0,1,0),(0,-1,0,0),(0,0,0,1)))
    def snapshot():
        return {b.name: [list(row) for row in conversion@b.matrix]
                for b in human.pose.bones if b.name.startswith(('RightArm','RightForeArm','RightHand','LeftArm','LeftForeArm','LeftHand'))}
    record = {'baseline': snapshot(), 'provenance': 'CC0-1.0 static pose data from existing Eclipse source; preview only'}
    candidate = json.loads(POSE.read_text())
    for name, basis in candidate['basis'].items():
        human.pose.bones[name].matrix_basis = Matrix(basis)
    bpy.context.view_layer.update()
    record['candidate'] = snapshot()
    (OUT/'poses.json').write_text(json.dumps(record, separators=(',',':')))

def launch():
    sys.path.insert(0, str(ROOT/'tools'))
    from development_storage import admit, LIMITS
    import godot_process
    from runtime_slot import RuntimeSlot
    from run import parse_args
    if OUT.exists():
        raise RuntimeError('Preserve existing capture')
    inputs = [Path(__file__), Path(__file__).with_suffix('.gd'), POSE,
              SOURCE/'Human.px9_eclipse.blend', SOURCE/'px9_motion.py',
              ROOT/'addons/characters/runtime/px9/Human.px9_eclipse.res',
              ROOT/'addons/characters/runtime/px9/Human.px9_eclipse.body.res']
    if RETRY:
        inputs.append(POSE_DATA)
    with RuntimeSlot(ROOT, exclusive=True) as slot:
        # Explicit user approval in this chat: +2 MiB for this pose review only.
        limits = dict(LIMITS, reports=LIMITS['reports']+2*1024*1024)
        admission = admit(ROOT, report_bytes=768*1024, scratch_bytes=0, world_bytes=0, limits=limits)
        identities = {str(p.relative_to(ROOT)): sha(p) for p in inputs}
        OUT.mkdir(parents=True)
        (OUT/'.retain').write_text('Pinned requested in-game baseline/current comparison. Cold retain after review.\n')
        if not RETRY:
            with (OUT/'blender.log').open('w') as log:
                result = subprocess.run([r'C:\Program Files (x86)\Steam\steamapps\common\Blender\blender.exe',
                    '--background','--factory-startup','--python-exit-code','3','--python',str(Path(__file__).resolve()),
                    '--','--pose-export'], stdout=log, stderr=subprocess.STDOUT, timeout=90)
            assert result.returncode == 0
        engine = parse_args([])[0].godot
        command = [engine,'--path',str(ROOT),'--rendering-method','forward_plus' if NORMAL else 'gl_compatibility','--resolution','1280x720',
                   '--position','80,80','--max-fps','60','--script',str(Path(__file__).with_suffix('.gd')),
                   '--','--grip-output='+str(OUT),'--grip-poses='+str(POSE_DATA)]
        with (OUT/'game.log').open('w') as log:
            process = slot.launch(godot_process.start, command, stdout=log, stderr=subprocess.STDOUT)
            try: code = process.wait(timeout=240)
            except subprocess.TimeoutExpired:
                process.terminate();process.wait(timeout=15);code='timeout'
            finally:
                if hasattr(process,'close'):process.close()
        record = {'exit_code':code,'command':command,'captures_present':all((OUT/(n+'.jpg')).exists() for n in ('baseline','candidate')),'admission':admission,'inputs':identities,
                  'unchanged_inputs':all(sha(ROOT/p)==v for p,v in identities.items()),
                  'scope':'Actual temporary game world, existing player camera and first-person mesh renderer; static pose overrides only. No animation propagation or saves.',
                  'owned_files':{p.name:sha(p) for p in OUT.iterdir() if p.is_file()}}
        (OUT/'run.json').write_text(json.dumps(record,indent=2))
        assert sum(p.stat().st_size for p in OUT.iterdir() if p.is_file()) <= 768*1024
        print(json.dumps({'exit_code':code,'output':str(OUT)}))

if __name__ == '__main__':
    export_pose() if '--pose-export' in sys.argv else launch()
