# SPDX-License-Identifier: 0BSD
"""Unscored stock R4 comparisons. No custom engine, persistent save, or normal-play toggle."""
import argparse
import base64
from compression import zstd
import hashlib
import json

import run_joint_piles as piles
from analyze_fixed_simulation import ENGINE
from run_resident_contact_cases import FIXTURE, QUIET, digest, receipt, require

PILES = ('pile', 'ground_pile')
CASES = ('cost', 'grip', 'obstruction', 'membership', 'views', *PILES)


def check_run(stamp, case, pieces, history, pin):
    run, folder = receipt(stamp)
    result = run['result']
    cmd = run['command']
    view = case == 'views'
    require(run['fixed_inputs'] == pin and run['verified_after'] and 'joint_build' not in pin
            and run['scope'] == FIXTURE and run['utc'] == stamp and run['previous'] == history
            and run['engine_sha256'] == pin['engine'] == ENGINE
            and run['fallen_check'] == case and run['fallen_pieces'] == pieces
            and run['mode'] == run['contact_cell'] == 'M' and not run['persistent'] and not run['packaged']
            and result['private_desktop'] and result['runtime_slot']['qualified']
            and result['process_observer']['passed'] and not result['diagnostics']
            and result['launch_inputs']['sha256'] == hashlib.sha256(json.dumps(pin,sort_keys=True).encode()).hexdigest()
            and len(result['process_observer']['rows']) >= 2
            and all(row[1:3] == [1,QUIET] for row in result['process_observer']['rows']),
            'Different launch or uncontrolled environment')
    require(run['headless'] is not view and result['isolated_render'] is view
            and ('--headless' in cmd) is not view and ('--isolated-render' in cmd) is view
            and ('--tf-paired-hand' in cmd) == (pieces==33) and '--fallen-rig='+str(pieces) in cmd
            and all(flag in cmd for flag in ('--temporary','--contact-proof','--tf-resident-model'))
            and cmd[cmd.index('--fixed-fps')+1]=='60', 'Changed test selection')
    if case in PILES:
        return
    stopped = not result['passed']
    if stopped:
        log = piles.console(stamp)
        item = next(l[12:] for l in log.splitlines() if l.startswith('FALLEN_DATA '))
        outcome = json.loads(zstd.decompress(base64.b64decode(item,validate=True)))
        require(not outcome['failure'] and outcome['notes'] and outcome['test']==case
                and outcome['rig']==pieces and case in ('grip','views','obstruction','cost')
                and 'FALLEN_CHECK passed=false' in log, 'Failure outside measured cases')
        print('Rejected observations',str(outcome['notes'])[:380],flush=True)
    require(result['exit_code']==int(stopped) and '--fallen-check='+case in cmd
            and run['required_text']=='FALLEN_CHECK passed=true' and result['required_text_found'] is not stopped,
            'Incomplete non-pile test')
    if view:
        require(run['views_sha256'] and (not (folder/'views.png').exists()
                or digest(folder/'views.png')==run['views_sha256']), 'Changed image')
    flags = [x for x in cmd if x.startswith('--tf-')]
    require(flags == ['--tf-world-residents','--tf-collision-readiness','--tf-resident-recovery',
                      '--tf-resident-authority','--tf-first-use','--tf-resident-model']
            + (['--tf-paired-hand'] if pieces==33 else []), 'Unexpected runtime option')


def schedule(case):
    if case=='cost':
        return [45,45,45,33,33,45]
    if case=='views':
        return [45,33]  # Qualitative replay only, outside timing.
    return [45,45,33,33]


def series(case, stamps):
    """Stop a rejected pile at its first bad observation, including the failing solve."""
    pile = case in PILES
    require(stamps, 'Missing comparison receipts')
    pin = receipt(stamps[0])[0]['fixed_inputs']
    seen = []
    references = {}
    for i, pieces in enumerate(schedule(case)):
        base = references.get(pieces)
        require(i<len(stamps), 'Missing scheduled run')
        stamp = stamps[i]
        require(stamp not in seen, 'Duplicate process')
        check_run(stamp,case,pieces,seen,pin)
        if pile:
            current = piles.read(stamp,case,'steam',seen,base,fallen=pieces)
            if not base:
                references[pieces] = current
                proof = piles.audit.reconstruct(stamp)[case]
                print('reconstructed',proof['joints'],proof['peak'],flush=True)
                require(current[3]['failure'] or proof['joints']==1082*8*14, 'Missing completed gaps')
        seen.append(stamp)
        if pile and pieces==33 and current[3]['failure']:
            print('REJECTED',case,current[3]['failure'],flush=True)
            break
    require(seen==stamps, 'Unexpected additional runs')
    print('FALLEN_RECORDS',case,*seen,flush=True)
    return seen


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('case',choices=CASES)
    parser.add_argument('--verify',nargs='+',required=True)
    options = parser.parse_args()
    series(options.case,options.verify)


if __name__ == '__main__':
    main()
