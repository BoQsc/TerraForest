# SPDX-License-Identifier: 0BSD
"""Verify live-editor automatic invalidation; restore authored bytes in finally.

Reserves 512 KiB logs/receipt, 64 MiB regenerable asset headroom and no world.
Only bounded logs and receipts are retained; the compiler owns two ready bakes.
Earlier rejected artifacts have explicit per-artifact .retain pins.
"""
import datetime
import hashlib
import json
import os
from pathlib import Path
import godot_process

from development_storage import admit
from run import ROOT, parse_args


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    config, _ = parse_args([])
    admission = admit(ROOT, report_bytes=512*2**10, scratch_bytes=64*2**20, world_bytes=0)
    folder = ROOT/'reports/render_bake_refresh'/datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S%fZ')
    folder.mkdir(parents=True)
    report = dict(admission=admission, checks=[], passed=False)
    current = ROOT/'addons/structures/derived_render/current.json'
    def run(label, extra, expected=0):
        command = [config.godot, '--headless', '--path', str(ROOT), '--log-file', str(folder/(label+'.engine.log')), *extra]
        result = godot_process.run(command, capture_output=True, text=True, timeout=180)
        log = result.stdout+result.stderr
        (folder/(label+'.log')).write_text(log[-65536:], encoding='utf-8')
        report['checks'].append(dict(label=label, exit_code=result.returncode, log=label+'.log'))
        if result.returncode != expected or (expected == 0 and ('ERROR:' in log or 'SCRIPT ERROR' in log)):
            raise RuntimeError(label+' failed; see '+str(folder))
        return log
    ensure = ['--script', 'res://tools/ensure_render_bake.gd']
    source = None
    original = None
    original_stat = None
    try:
        run('initial', ensure)
        before = json.loads(current.read_text())
        source = ROOT/before['paths'][0][6:]
        original = source.read_bytes()
        original_stat = source.stat()
        os.utime(source, ns=(original_stat.st_atime_ns,original_stat.st_mtime_ns+2_000_000_000))
        assert 'reused=true' in run('timestamp_only', ensure)
        assert json.loads(current.read_text())['key'] == before['key']
        marker = b'[resource]\n'
        normalized = original.replace(b'\r\n',b'\n')
        assert normalized.count(marker) == 1
        head, body = normalized.split(marker)
        import re
        if re.search(rb'^resource_name = ',body,re.M):
            body=re.sub(rb'^resource_name = .*$',b'resource_name = "automatic render bake probe"',body,count=1,flags=re.M)
        else:
            body=b'resource_name = "automatic render bake probe"\n'+body
        changed=head+marker+body
        source.write_bytes(changed)
        run('stale_export_gate', ensure+['--','--check-only'], expected=2)
        # This is the ordinary enabled EditorPlugin, not a direct compiler call.
        run('editor_automatic_rebuild', ['--editor','--max-fps','60','--quit-after','600'])
        edited=json.loads(current.read_text())
        assert edited['key'] != before['key']
        run('fresh_export_gate', ensure+['--','--check-only'])
        assert sha(source) == hashlib.sha256(changed).hexdigest(), 'Concurrent source edit; refuse restoration'
        report['automatic_rebuild']=True
        report['timestamp_only_skipped']=True
        # All current pack textures are embedded Images. Change one real RGB
        # byte in that authored image, then let the ordinary editor service
        # rebuild it; metadata-only invalidation is not sufficient coverage.
        import base64
        match=re.search(rb'PackedByteArray\("([A-Za-z0-9+/=]+)"\)',changed)
        assert match is not None
        pixels=bytearray(base64.b64decode(match.group(1)));pixels[0]^=1
        texture_changed=changed[:match.start(1)]+base64.b64encode(pixels)+changed[match.end(1):]
        assert source.read_bytes()==changed, 'Concurrent source edit; refuse texture probe'
        changed=texture_changed;source.write_bytes(changed)
        run('texture_stale_gate',ensure+['--','--check-only'],expected=2)
        run('texture_editor_rebuild',['--editor','--max-fps','60','--quit-after','600'])
        texture_receipt=json.loads(current.read_text())
        assert texture_receipt['key']!=edited['key']
        assert texture_receipt['inputs']['res://'+source.relative_to(ROOT).as_posix()]==sha(source)
        run('texture_fresh_gate',ensure+['--','--check-only'])
        report['texture_rebuild']=True
    finally:
        if source is not None and original is not None:
            # Never overwrite a different simultaneous author edit.
            actual=source.read_bytes()
            if actual not in (original,locals().get('changed',original)):
                raise RuntimeError('Authored source changed concurrently; retained without restoration: '+str(source))
            source.write_bytes(original)
            os.utime(source,ns=(original_stat.st_atime_ns,original_stat.st_mtime_ns))
            report['source_restored']=sha(source)==hashlib.sha256(original).hexdigest()
            run('restored_bake',ensure)
        (folder/'run.json').write_text(json.dumps(report,indent=2)+'\n')
    report['passed']=True
    (folder/'run.json').write_text(json.dumps(report,indent=2)+'\n')
    print('PASS',folder)


if __name__ == '__main__':
    main()
