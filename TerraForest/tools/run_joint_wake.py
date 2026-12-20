# SPDX-License-Identifier: 0BSD
"""Verify the sealed partial-wake group after its reference wrist stop."""
import argparse

import run_joint_piles as trial
from run_joint_piles import require

REFERENCE='20261220T003439584518Z'
DIGEST='826e7b9ed9877db5b08535b9cd96cd3b43de50308d43d451b4f7da0eb7501644'
ROOM='ground_pile'


def original(row):
    ref,_,digest,data=row
    require(ref==REFERENCE and digest==DIGEST and data['steps']==1037 and data['rows']==8322 and
            data['failure']==[ROOM,1037,8322,1042,[6,['joint',1042,'Physical_RightHand',.173243075609207]]],
            'The partial reference did not reproduce the original wrist stop')


def schedule(stamps):
    require(len(stamps) in (4,6) and stamps[0]==REFERENCE and len(set(stamps))==len(stamps),
            'Unexpected partial schedule')
    seen=[]
    sources={}
    for i,mode in enumerate(trial.PARTIAL):
        base=sources.get(mode)
        require(i<len(stamps),'Missing repeat')
        stamp=stamps[i]
        row=trial.read(stamp,ROOM,mode,seen,base)
        require(all(other[1]==row[1] for other in sources.values()),'Mixed inputs')
        require(trial.telemetry(trial.console(stamp),mode)['version']==2,'Missing JC2 report')
        seen.append(stamp)
        if mode=='partial_control':
            original(row)
        if not base:
            sources[mode]=row
            count=trial.audit.reconstruct(stamp)[ROOM]['joints']
            print('Independent anchor distances',count,flush=True)
            if mode=='partial_control':
                require(count==14*(8*1037+6),'Lost reference prefix')
            elif not row[3]['failure']:
                require(count==121184,'Incomplete candidate')
                print('  first change',trial.first_change(REFERENCE,stamp),flush=True)
        if mode=='partial_coupled' and row[3]['failure']:
            require(len(seen)==len(stamps),'Work after a rejection')
            print('REJECTED partial',*seen,flush=True)
            return False
    print('Verified partial',*seen,flush=True)
    return True


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--verify',nargs='+',required=True)
    args=parser.parse_args()
    passed=schedule(args.verify)
    if not passed:
        raise SystemExit(1)


if __name__=='__main__':
    main()
