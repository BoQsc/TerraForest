# SPDX-License-Identifier: 0BSD
"""Rebuild the editable Alder Run structural source. No editor or world launch."""
from pathlib import Path
import json
import sys

HOME = Path(__file__).resolve().parent
sys.path.insert(0,str(HOME.parents[1]/"kits"))
from modules import Structure, guard, hip, switchback, STONE, PINE, SETTS, ROOF, PARQUET, LINO, TREAD

MODELS = {
    "sawlog": ["Pine sawlog","wood",130],
    "log_bunk": ["Loaded log bunk","wood",420],
    "board_pack": ["Banded pine boards","wood",240],
    "stair_side": ["Industrial stair rail","metal",120],
    "guard": ["Industrial guardrail","metal",120],
    "leg": ["Bolted steel support","metal",200],
    "sash_1": ["Narrow factory sash","metal",65],
    "sash_2": ["Wide factory sash","metal",90],
    "pendant": ["Workshop pendant","metal",65],
    "fork_post": ["Braced timber post","wood",180],
    "sign": ["Alder Run enamel sign","metal",85],
    "tally": ["Timber tally board","wood",60],
    "bandsaw": ["Bandsaw and feed rollers","metal",340],
    "mast": ["Radio mast","metal",110],
    "bench": ["Plank bench","wood",100],
    "desk": ["Dispatch desk","wood",140],
    "rim": ["Bolted fascia","wood",90],
    "yard_fence": ["Timber yard fence","wood",125],
    "cross_brace": ["Stair frame bracing","metal",130],
    "jamb": ["Door jamb","wood",65],
    "head": ["Door head","wood",65]
}


def room(s, x0, x1, z0, z1, floor, height, finish, openings, entrance):
    """Fill perimeter around actual two-metre sash holes and a full-height door."""
    holes = set()
    for x,z,w,side in openings:
        for i in range(w):
            holes.add((x if side else x+i,z+i if side else z))
        s.part("sash_"+str(w),x+(.5 if side else w/2),floor+1,z+(w/2 if side else .5),side)
    for x in range(x0,x1):
        for z in range(z0,z1):
            if x not in (x0,x1-1) and z not in (z0,z1-1):
                continue
            if (x,z) in entrance:
                continue
            for y in range(height):
                if (x,z) in holes and y in (1,2):
                    continue
                s.cell(x,floor+y,z,finish if y or floor else STONE)


def lookout(s):
    # The service floor connects to the intermediate stair landing.
    for floor in (0,6):
        openings = [(dx,-7,1,0) for dx in ((3,6) if floor==0 else (6,))]
        openings += [(x,-10,1,1) for x in (2,7)]
        if floor == 0:
            openings.append((2,-8,1,1))
        doors = {(4,-7),(5,-7)} if floor==0 else {(3,-7)}
        room(s,2,8,-12,-6,floor,3,STONE if floor==0 else PINE,openings,doors)
        room(s,2,8,-12,-6,floor+3,3,PINE,[(6,-7,1,0),(2,-10,1,1)],set())
        s.deck(3,7,-11,-7,floor+6,PARQUET if floor else PINE)
    for y in (6,12):
        s.part("desk",5.5,y,-10.51)
    s.part("desk",4.47,0,-10.45)
    s.deck(2,4,-6,-4,6,TREAD)
    for x in (2.065,3.935):
        guard(s,x,6,-6,2,True)
    # A cantilevered ring around the shaft. Never fill the stairwell with a solid core.
    for x in range(0,10):
        for z in range(-14,-5):
            if not (2<=x<8 and -12<=z<-6):
                s.cell(x,11,z,PINE,8)
    s.deck(2,4,-5,-4,12,TREAD)
    guard(s,0,12,-14.06,10)
    for x in (.064,9.936):
        guard(s,x,12,-14,9,True)
    guard(s,0,12,-4.94,2)
    guard(s,4,12,-4.94,6)
    for x in (2.065,3.935):
        guard(s,x,12,-5,1,True)
    # Glazing occupies real openings, removable through the normal object system.
    openings = [(x,-13,2,0) for x in (2,4,6)]
    openings += [(x,-7,2,0) for x in (4,6)]
    openings += [(x,z,2,1) for x in (1,8) for z in (-12,-10)]
    openings += [(x,-8,1,1) for x in (1,8)]
    room(s,1,9,-13,-6,12,3,PINE,openings,{(2,-7),(3,-7)})
    hip(s,-1,-15,15,12)
    for x in range(1,9):
        for z in range(-13,-5):
            if (x,15,z) not in s.cells:
                s.cell(x,15,z,PINE,9)
    s.part("mast",5,18,-9)
    s.part("pendant",5,14.479,-9)
    s.part("pendant",5,10.48,-9)
    s.part("pendant",5,4.48,-9)
    # Two opposed runs per six metres. Round-trip routes use the same landings.
    path = switchback(s,2,0,-4,pairs=2,rear_exits=(6,),frame=True)
    for x in (1,5,7,9):
        s.part("rim",x,11.84,-4.888)
    # A drip edge separates timber from stone. Bolted rims wrap the balcony front.
    for z in (-11,-9,-7):
        s.part("rim",1.887,3.105,z,3)
    for z in (-13,-11,-9,-7):
        s.part("rim",-.113,11.84,z,3)
    s.part("pendant",1.35,10.48,-7.7)
    return path


def office(s):
    room(s,10,20,-6,3,0,3,PINE,[(11,2,2,0),(15,2,2,0),(19,-4,2,1),
          (19,-1,2,1),(10,-4,2,1),(11,-6,2,0),(16,-6,2,0)],{(13,2),(14,2)})
    s.deck(10,20,-6,3,4,ROOF,9)
    for x in range(9,21):
        for z in range(-7,6):
            if 10<=x<20 and -6<=z<3:continue
            s.cell(x,3,z,ROOF,9)
    for x in (10.5,15,19.5):
        s.part("fork_post",x,0,5.25)
    for x in (12,17):
        s.part("pendant",x,2.48,4)
    s.part("pendant",14,2.48,0)
    for x in (10,12,14,16,18,20):
        s.part("rim",x,2.845,5.864)
    for x in (13.075,14.925):
        s.part("jamb",x,0,2.5)
    s.part("head",14,2.86,2.5)
    s.part("bench",11.99,0,3.48)
    s.part("desk",12.21,0,.035)
    s.part("desk",17,0,-4.55)
    s.part("sign",17.84,3.14,6.065)
    s.part("tally",18.41,.49,3.05)
    # Inner manager's room, with a two-cell opening off dispatch.
    for x in (11,12,15,16,17,18):
        for y in range(3):s.cell(x,y,-2,PINE)


def mill(s):
    s.deck(-19,-4,-10,-2,1,PINE,1)
    for x in range(-19,-4):
        for y in range(1,4):s.cell(x,y,-10,PINE)
    for x in range(-20,-3):
        for z in range(-11,-1):
            s.cell(x,4,z,ROOF,9)
    for x in (-18,-14,-9,-5):
        s.part("fork_post",x,1,-2.62)
    for x in range(-19,-3,2):
        s.part("rim",x,3.85,-1.18)
    for x in (-16,-11,-7):
        s.part("pendant",x,3.48,-3.3)
    for x in (-16.5,-11.65,-6.8):
        for z in (-8.25,-6.72):
            s.part("board_pack",x,1,z)
            s.part("board_pack",x,2.206,z)
    for x in (-16.4,-6.94):
        s.part("board_pack",x,1,-4.38)
    s.part("bandsaw",-11.53,1,-4.44)
    for x in (-13,-12,-11):
        s.cell(x,0,-2,TREAD,3,2)
    for z in (5,8):
        s.part("log_bunk",-13.6,0,z)
    s.part("log_bunk",-7.27,0,7.88,1)
    s.part("sawlog",-10.41,0,7.2,1)
    for x in (-14,-11,-8,-5,5):
        s.part("yard_fence",x,0,10.66)
    for z in (-8,-5,-2,1,4):
        s.part("yard_fence",-19.68,0,z,1)


def design():
    s = Structure("alder_run")
    for x in range(-20,21):
        for z in range(-14,11):
            if (z>=6 and (x>=19 or x<-16)) or (z>=9 and x>=8) or (z<-10 and (x<0 or x>=15)):
                continue
            if x<-4 and z>=4 and x<-15:continue
            floor = SETTS
            if 8<=x<18 and -3<=z<6:floor = PARQUET if z < 1 else LINO
            if 1<=x<7 and -11<=z<-5:floor = LINO
            s.cell(x,-1,z,floor)
    tower = Structure("alder_run")
    path = lookout(tower)
    path[4:4]=[[3.5,6,-5.1],[3.5,6,-6.5],[3.5,6,-7.7],[4,6,-8.5],[3.5,6,-7.7],[3.5,6,-6.5],[3.5,6,-5.1],[3,6,-3]]
    path += [[3,12,-4.5],[3,12,-7],[5,12,-9]]
    path = s.assemble(tower,(13,0,-3),turns=3,route=path)
    dispatch = Structure("alder_run")
    office(dispatch)
    s.assemble(dispatch,(-2,0,3))
    mill(s)
    return s,path


def outputs():
    site,path=design()
    recipe = {"schema":1,"license":"CC0-1.0","id":"place.next.alder_run","revision":7,
              "marker":7201,"label":"Alder Run Forestry Depot",
              "description":"Follow the loading apron past the saw shed to dispatch and the lookout stairs.",
              "minimum_generator":29,"terrain":{"pad":[-16,12,0,22,12,6],"approach":[10,20,0,3,8,6]},
              "models":MODELS,"materials":{"iron":["expansion",5],"zinc":["expansion",5],"strap":["yard",6],"paint":["expansion",5]},
              "lights":[["pendant",[0,-.22,0],"ffb667",1.4,5.2,False]]}
    recipe["landscape"] = json.loads((HOME / "landscaping.json").read_bytes())
    walk=[[0,0,10],[0,0,3],[6,0,0],[7.35,0,-3.6],[7.65,0,-6],[10,0,-6]]+path
    review={"schema":1,"license":"CC0-1.0","seeds":[1703,42,0],"observer":[.5,2,7],
            "approach":[[0,16],[0,12]],"interior":walk,
            "return":list(reversed(walk[:-1]))+[[0,14],[0,18]],
            "views":[["yard",[10,4.2,30],[.95,6.9,-4],48.5],
                     ["stairs",[20.3,6.1,-3.7],[10.5,6.25,-8.3],68],
                     ["stock",[-2.8,2.8,10.35],[-12.6,1.36,.3],48],
                     ["tower",[17.6,15.2,3.6],[6.8,11.55,-8.6],43],
                     ["office",[7.5,1.95,16],[13.2,1.6,5],44],
                     ["plan",[0,51,2],[0,0,-2],51],
                     ["district",[0,93,6],[0,0,-6],58]]}
    # Keep this staging space clear without creating a gameplay object or a spawn.
    reserved = {"schema":1,"license":"CC0-1.0","clearances":[
        {"name":"Future forestry utility truck","min":[-18,0,0],"size":[7,3.5,3.5],"forward":"+X"}]}
    return {"reservations.json":(json.dumps(reserved,indent=2)+"\n").encode(),
            "building.tres":site.serialize(recipe["label"],[-21,-1,-16,43,24,28]),
            "world.json":(json.dumps(recipe,indent=2)+"\n").encode(),
            "review.json":(json.dumps(review,indent=2)+"\n").encode()}


if __name__=="__main__":
    import argparse
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write",action="store_true",help="Replace Alder Run authoring sources")
    args=parser.parse_args()
    for name,data in outputs().items():
        target=HOME/name
        if args.write:target.write_bytes(data)
        elif target.read_bytes().replace(b"\r\n",b"\n")!=data:raise SystemExit("Stale "+name)
    scene,_=design()
    print(len(scene.cells),"native cells,",len(scene.parts),"model attachments")
