# SPDX-License-Identifier: 0BSD
"""Read-only topology and weight-connectivity inspection; stdout only."""
from pathlib import Path
import json
import sys
import bpy

def inspect(body):
    adjacent={v.index:set() for v in body.data.vertices}
    for edge in body.data.edges:
        a,b=edge.vertices;adjacent[a].add(b);adjacent[b].add(a)
    result={}
    for side in ('Right','Left'):
        for family in ('Thumb','Index','Middle','Ring','Pinky'):
            ids={v.index for v in body.data.vertices if sum(g.weight for g in v.groups
                if body.vertex_groups[g.group].name.startswith(side+'Hand'+family))>.5}
            groups=[]
            while ids:
                start=ids.pop();pending=[start];group=[start]
                while pending:
                    fresh=adjacent[pending.pop()]&ids
                    ids-=fresh;pending.extend(fresh);group.extend(fresh)
                groups.append(group)
            result[side+family]={'component_sizes':sorted([len(g) for g in groups],reverse=True),
                'small_islands':[g for g in groups if len(g)<6]}
    return result

if __name__=='__main__':
    root=Path(__file__).resolve().parents[2]
    sys.path.insert(0,str(root/'addons/characters/runtime/px9/source'))
    import author_px9_first_person as author
    author.setup()
    print('FINGER_SKIN_TOPOLOGY',json.dumps(inspect(bpy.data.objects['Human_FP_Hands'])))
