# SPDX-License-Identifier: 0BSD
"""Check historical anchor offsets and the centroid-preserving translation bound offline."""
import math
import struct

from analyze_resident_ankle import project, rig, PARENTS, NAMES, safety
from run_resident_contact_cases import receipt, read_check_console, payload, require

CASES = (('20261218T105058339144Z',53,'RightLeg',.09370912836945061),
         ('20261218T060633837496Z',51,'LeftFoot',.09569245039679154),
         ('20261218T105112980055Z',68,'RightHand',.1430994158841065))
MASS = (10,19,4.5,2.2,1.5,.75,2.2,1.5,.75,7,3.2,1.25,7,3.2,1.25)
ORIGIN = (0.,0.,0.)


def plus(a,b):
    return tuple(x+y for x,y in zip(a,b,strict=True))


def minus(a,b):
    return tuple(x-y for x,y in zip(a,b,strict=True))


def weighted(v):
    require(len(v)==len(MASS),'Missing mass')
    return tuple(math.fsum(m*x for m,x in zip(MASS,col))/sum(MASS) for col in zip(*v))


def records():
    for stamp,tick,name,gap in CASES:
        log=read_check_console(receipt(stamp)[1]).decode('utf-8-sig')
        witness=payload(log,'PHYSICAL_LIMIT ')
        require([witness[k] for k in ('room','id','tick','generation')]==['pile',4,tick,164],
                'Unexpected failed solve')
        frames=safety.anchors(witness)
        part='Physical_'+name
        require(math.isclose(frames[part][3],gap,abs_tol=1e-12,rel_tol=0) and frames[part][1]<.08
                and frames[part][2]==frames[part][3]>=.08, 'Lost failed pin')
        poses=[rig.vectors(m[-1],20) for m in witness['members']]
        offsets=[ORIGIN]
        for i in range(1,len(poses)):
            child=poses[i]
            parent=poses[PARENTS[i]]
            require(child[10:14]==child[14:18], 'Different direct state')
            d=minus(project(child[10:14],child[0]),project(parent[10:14],child[1]))
            require(abs(math.hypot(*d)-frames['Physical_'+NAMES[i]][3])<1e-12,'Derived pin mismatch')
            offsets.append(d)
        yield stamp,name,poses,offsets


def reference(d):
    # Independent construction. Fix the root, close every child to the
    # already corrected parent and then translate the result as one body.
    unbalanced=[ORIGIN]
    for i in range(1,len(d)):
        unbalanced.append(minus(unbalanced[PARENTS[i]],d[i]))
    drift=weighted(unbalanced)
    return [minus(b,drift) for b in unbalanced]


def assess(poses,d,changes):
    require(len(changes)==15 and all(math.dist(a,b)<1e-12 for a,b in
            zip(reference(d),changes,strict=True)), 'Native and reference corrections differ')
    require(math.hypot(*weighted(changes))<1e-12,'Changed center of mass')
    # Stored body origins are real32. This models rounding at the stored
    # origin only. It cannot infer Jolt's hidden COM or replay collisions.
    def f32(x):
        return struct.unpack('<f',struct.pack('<f',x))[0]
    moved = []
    for pose,delta in zip(poses,changes,strict=True):
        moved.append([tuple(map(f32,plus(pose[14],delta))),*pose[15:18]])
    before=max(math.hypot(*a) for a in d)
    after=max(math.dist(project(moved[i],poses[i][0]),project(moved[PARENTS[i]],poses[i][1]))
              for i in range(1,len(d)))
    require(0<=after<1e-5 and .08<=before,'Unexpected algebra replay')
    return dict(in_mm=before*1000,out_mm=after*1000,peak_shift_mm=max(math.hypot(*c) for c in changes)*1000)


if __name__=='__main__':
    for stamp,name,poses,d in records():
        print(stamp,name,assess(poses,d,reference(d)))
