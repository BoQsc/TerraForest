# SPDX-License-Identifier: 0BSD
"""Bounded native coastal job and legacy outdoor parity checks; no saved worlds."""
import json
import godot_process
import subprocess
import time
from pathlib import Path
from check_desert_content import source_inputs
from cleanup_generation_copies import lease
from development_storage import admit
from generate_api_reference import retain_previous
from retained_artifacts import digest
from review_desert_content import wait_idle
from run import ROOT, parse_args

def main():
    wait_idle()
    allocation=admit(ROOT,report_bytes=512*1024,scratch_bytes=0,world_bytes=0)
    base=ROOT/'reports/desert_coastal';base.mkdir(exist_ok=True)
    with lease(base/'check'):
        wait_idle()
        folder=base/str(time.time_ns());folder.mkdir()
        receipt={'status':'Running','admission':allocation,'scope':'Native coastal analytic fixture plus unchanged legacy proposal/publication parity; no saved worlds','lifecycle':'Two ready runs; verified receipt-owned archival after process exit'}
        engine=parse_args([])[0].godot
        inputs=source_inputs(engine)
        for path in [ROOT/'tests/desert_coastal_job.gd',ROOT/'tests/outdoor_support_batches.gd',ROOT/'tests/fixtures/outdoor_generation_reference.gd',ROOT/'addons/world_runtime/native/outdoor_generation.cpp']:
            inputs[str(path.relative_to(ROOT))]=digest(path)
        receipt['inputs']=inputs
        try:
            for index,script in enumerate(['desert_coastal_job','outdoor_support_batches']):
                command=[parse_args([])[0].godot,'--headless','--path',str(ROOT),'--log-file',str(folder/f'engine_{index}.log'),'--script',f'res://tests/{script}.gd']
                with (folder/f'console_{index}.log').open('w',encoding='utf-8') as stream:
                    result=godot_process.run(command,stdout=stream,stderr=subprocess.STDOUT,timeout=90)
                text=(folder/f'console_{index}.log').read_text(encoding='utf-8')
                if result.returncode or any(marker in text for marker in ['ERROR:','WARNING:','FAIL ']) or 'failures=0' not in text:raise ValueError('Strict native check failed: '+script)
            if any(digest(ROOT/name if not Path(name).is_absolute() else Path(name))!=value for name,value in inputs.items()):raise ValueError('Inputs changed during native qualification')
            receipt['status']='Ready'
        except Exception as error:
            receipt.update(status='Failed',error=str(error));raise
        finally:
            receipt['members']={p.name:digest(p) for p in folder.iterdir() if p.is_file()}
            receipt['outputs']=dict(receipt['members'])
            (folder/'receipt.json').write_text(json.dumps(receipt,indent=2)+'\n')
        retain_previous(base,folder,'desert_coastal')
    print(folder)
    return 0

if __name__=='__main__':raise SystemExit(main())
