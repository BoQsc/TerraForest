# SPDX-License-Identifier: 0BSD
"""Fail-closed M02 candidate audit; historical M01 acceptance stays immutable."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess

ROOT=Path(__file__).resolve().parents[1]
REPO=ROOT.parent

def sha(path):
    with path.open('rb') as stream:return hashlib.file_digest(stream,'sha256').hexdigest()

def git(*args):return subprocess.check_output(['git',*args],cwd=REPO)

def check(staged=False):
    errors=[]
    plan=json.loads((ROOT/'docs/MIGRATION_REQUIREMENTS.json').read_text())
    milestone=next(row for row in plan['planned_milestones'] if row['id']=='M02')
    stages=milestone['stages']
    if {s['id'] for s in stages}!={'S00','S01','S02','S03','S04','S05','S06','S07'}:errors.append('Incomplete stage inventory')
    for stage in stages:
        if not stage['status'].startswith('Complete'):errors.append(stage['id']+': acceptance remains open')
        if not stage.get('before') or not stage.get('after') or not stage.get('evidence'):errors.append(stage['id']+': missing before/after evidence')
    completion=milestone.get('completion',{})
    receipt=completion.get('receipt',{})
    path=ROOT/receipt.get('path','__missing__')
    validation={}
    if not path.is_file() or sha(path)!=receipt.get('sha256'):errors.append('Missing or changed final validation receipt')
    else:validation=json.loads(path.read_text())
    if validation.get('comparison_passed') is not True:errors.append('Required cumulative comparisons have not passed')
    required={'native_document','normal_workflow','publication_fault','fresh_process','shoreline','legacy_controls','cost','compilation','api','native_builds','preservation'}
    gates=validation.get('gates',{})
    if set(gates)!=required or not all(value is True for value in gates.values()):errors.append('Required final gate set is incomplete or failed')
    for record in validation.get('evidence',[]):
        item=ROOT/record['path']
        if not item.is_file() or sha(item)!=record['sha256']:errors.append('Changed evidence: '+record['path'])
    baseline=ROOT/'reports/workshop_variant/s00_complete/20261130T202619Z/run.json'
    originals=json.loads(baseline.read_text())['user_files']
    for name,value in originals.items():
        target=REPO/name
        if not target.is_file() or sha(target)!=value:errors.append('Original user file changed: '+name)
    allowed={r['path'] for r in milestone['file_dispositions']}
    allowed|={p+'.uid' for p in allowed if p.endswith(('.gd','.gdextension','.cs'))}
    allowed|={'docs/BUILDING_WORKSHOP_MILESTONE.md','docs/ADDON_MIGRATION_TRACKER.md','docs/WORLD_FOUNDATION_STATUS.md','docs/MIGRATION_REQUIREMENTS.json'}
    runtime=validation.get('source_files',{})
    for name,value in runtime.items():
        if not (ROOT/name).is_file() or sha(ROOT/name)!=value:errors.append('Validated source changed: '+name)
    paths=git('diff','--cached','--name-only','-z').decode().split('\0') if staged else []
    if staged and not any(paths):errors.append('Empty candidate')
    for name in filter(None,paths):
        if name in originals:errors.append('Original user file staged: '+name)
        if not name.startswith('TerraForest/') or name[12:] not in allowed:errors.append('Unmapped candidate file: '+name)
        if name.endswith('.gd') and not (REPO/(name+'.uid')).is_file():errors.append('Missing Godot identity: '+name)
        if name.startswith('TerraForest/') and not name.startswith('TerraForest/docs/') and name[12:] not in runtime and not name.endswith('.uid'):errors.append('Candidate lacks final source identity: '+name)
        if (REPO/name).is_file() and git('show',':'+name)!= (REPO/name).read_bytes():errors.append('Index differs from validated working file: '+name)
    return errors

def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--staged',action='store_true');args=parser.parse_args()
    errors=check(args.staged)
    print(json.dumps({'passed':not errors,'errors':errors,'head':git('rev-parse','HEAD').decode().strip(),
                      'candidate_tree':git('write-tree').decode().strip() if args.staged and not errors else None},indent=2))
    return int(bool(errors))

if __name__=='__main__':raise SystemExit(main())
