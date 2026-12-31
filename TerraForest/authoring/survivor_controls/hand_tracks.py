# SPDX-License-Identifier: 0BSD
"""Check every saved hand key against its supplied pose and wrist inputs, without a renderer."""
import argparse
import os
from pathlib import Path
import sys

# Avoid overlapping numerical workers for this offline check.
os.environ["OPENBLAS_NUM_THREADS"] = "1"
os.environ["OMP_NUM_THREADS"] = "1"
import numpy as np

from handoff import SOURCE, STAGE, BEFORE, digest
from publish import record, performance, document, fitted
from hand_source import PALM, ROWS
from correctives import Fit, wrist


class PlaybackEdge:
    """Track crease and fold risk from the exported vertices, before any camera projection."""

    def __init__(self, ids, ordered):
        raw = ordered.reshape(-1, 3)
        patch = raw[np.isin(raw, list(PALM)).any(axis=1)]
        if len(patch) != 262:
            raise ValueError("Unexpected palm triangles")
        self.faces = np.searchsorted(ids, patch)
        self.edges = []
        ridge = [i-2 for i in ROWS if i>=658] + [1423]
        for a,b in zip(ridge, ridge[1:]):
            hits = np.where((patch==a).any(axis=1) & (patch==b).any(axis=1))[0]
            if len(hits)!=2:
                raise ValueError("Open contour")
            self.edges.append(hits)
        self.across = np.searchsorted(ids, ridge[:3])
        self.peak = 0.
        self.turn = np.zeros(3)
        self.area = self.dot = 1.
        self.at = None
        self.n = 0

    @staticmethod
    def normal(v):
        size = np.linalg.norm(v, axis=-1)
        if not np.all(np.isfinite(size)) or size.min()<=1.e-12:
            raise ValueError("Collapsed surface")
        return v/size[...,None], size

    @staticmethod
    def degrees(a, b):
        return np.rad2deg(np.arccos(np.clip((a*b).sum(axis=-1),-1.,1.)))

    def measure(self, action, frame, ideal, shown):
        def triangles(v):
            a,b,c = (v[:,col] for col in self.faces.T)
            return self.normal(np.cross(b-a,c-a))
        target, initial = triangles(ideal)
        actual, final = triangles(shown)
        self.dot = min(self.dot, float((target*actual).sum(axis=-1).min()))
        self.area = min(self.area, float((final/initial).min()))
        a,b = np.array(self.edges).T
        folds = self.degrees(actual[:,a], actual[:,b])
        if folds.max()>self.peak:
            row,col = np.unravel_index(folds.argmax(), folds.shape)
            self.peak = float(folds[row,col])
            self.at = action,frame+int(row),int(col)
        p = self.across
        u,_ = self.normal(shown[:,p]-shown[:,p-1])
        v,_ = self.normal(shown[:,p+1]-shown[:,p])
        self.turn = np.maximum(self.turn, self.degrees(u,v).max(axis=0))
        self.n += final.size

    def summary(self, name, revised):
        print(name, self.n, "face samples, minimum area ratio to fitted pose",
              round(self.area,6), "normal dot", round(self.dot,6),
              "max turns", self.turn.round(3), "maximum fold", round(self.peak,4), self.at)
        if self.dot<=0 or self.area<.5:
            raise ValueError("Saved weights reversed or collapsed an outer palm face")
        if revised and self.peak>43.:
            raise ValueError("Sharp edge returned during playback")


def review(path):
    revised = digest(path)!=BEFORE
    packet = path.read_bytes()
    doc, start = document(packet)
    data, bind = fitted(packet)
    takes, rest = performance(packet)
    fit = Fit(dict(data,performance=takes),bind+rest)
    info = doc["extras"]["terraForest"]["fit"]

    def fetch(i):
        acc = doc["accessors"][i]
        view = doc["bufferViews"][acc["bufferView"]]
        if acc["componentType"] != 5126 or "byteStride" in view:
            raise ValueError("Unexpected hand channel encoding")
        at = start+view["byteOffset"]+acc.get("byteOffset",0)
        width = dict(SCALAR=1,VEC3=3)[acc["type"]]
        return np.frombuffer(packet,"<f4",width*acc["count"],at).reshape(-1,width)

    channels = {}
    for clip in doc["animations"]:
        for ch in clip["channels"]:
            if ch["target"]["path"]!="weights":
                continue
            node = doc["nodes"][ch["target"]["node"]]
            mesh = doc["meshes"][node["mesh"]]
            if not mesh["name"].startswith(("Open","Shaft")):
                continue
            sampler = clip["samplers"][ch["sampler"]]
            key = clip["name"],node["name"]
            if key in channels:
                raise ValueError("Duplicate hand curve")
            channels[key] = (fetch(sampler["input"]).ravel(),fetch(sampler["output"]).ravel())

    total = 0
    for name in ("OpenL","OpenR","ShaftL","ShaftR"):
        side = int(name.endswith("R"))
        shaft = name.startswith("Shaft")
        h = data["hands"]
        src = h["closed" if shaft else "base"]
        ordered = fit.array(src["i"],1,"<i4").ravel()
        ids, first, inverse = np.unique(ordered,return_index=True,return_inverse=True)
        if not PALM.issubset(set(ids)):
            raise ValueError("Missing palm")
        m = next(m for m in doc["meshes"] if m["name"]==name)
        labels = m["extras"]["targetNames"]
        prim = m["primitives"][0]

        def points(block):
            full = fetch(block["POSITION"])
            v = full[first]
            if not np.array_equal(full, v[inverse]):
                raise ValueError("Split point differs")
            return v.astype(float)
        base = points(prim["attributes"])
        modes = np.stack([points(t) for t in prim["targets"]]).reshape(len(labels),-1)
        if not np.isfinite(modes).all():
            raise ValueError("Nonfinite target")
        palm = np.isin(ids,list(PALM))
        signs = np.array([1. if side else -1.,1.,1.])
        initial = fit.array(src["v"])[ids]*signs
        if not np.array_equal(initial,base):
            raise ValueError("Incorrect bind")
        loose = None if shaft else 1.-fit.array(src["c"],4)[ids,3:]
        if not shaft and (np.any(loose[palm]) or not np.all(ids[palm]<921)):
            raise ValueError("Palm is influenced by a free digit")
        edge = None if shaft else PlaybackEdge(ids,ordered)
        worst = patch = squared = 0.
        peak = None
        count = 0
        for action,take in fit.takes:
            pose = take["poses"][side]
            if shaft != (pose in ("Slide","PowerGrip")):
                continue
            node = name if action.startswith("FP_") else "Fit"+name
            times, values = channels.pop((action,node))
            frames = fit.array(take["frames"],89)
            if len(times)!=len(frames) or not np.allclose(times,np.arange(len(times))/take["fps"],atol=1.e-6,rtol=0.):
                raise ValueError("Hand timebase mismatch "+action)
            weights = values.reshape(len(times),-1).astype(float)
            sign = signs.copy()
            label = {"Slide":"Feed","PowerGrip":""}.get(pose,pose)
            target = h["feed"] if label=="Feed" else h["poses"].get(label,src)
            if target.get("left"):
                sign[0]*=-1.
            goal = fit.array(target["v"])[ids]*sign
            amount = np.ones(len(times))
            if label in ("Feed","Fist","Point","Support","Cradle","Pinch"):
                amount = frames[:,84+side]
            for i,key in enumerate(labels):
                if not key.startswith("Flex") and not np.array_equal(weights[:,i],amount if key==label else np.zeros(len(times))):
                    raise ValueError(f"{action} mismatched gesture {key}")
            params = fit.array(take["joints"],34)[:,17*side:17*side+17]
            for k in range(0,len(times),48):
                section = slice(k,k+48)
                v = initial+(goal-initial)*amount[section,None,None]
                delta,_ = wrist(v,np.zeros_like(v),params[section],loose)
                shown = base+(weights[section]@modes).reshape(v.shape)
                if edge is not None:
                    edge.measure(action,k,v+delta,shown)
                error = np.linalg.norm((v+delta-shown)*1000.,axis=-1)
                if not np.isfinite(error).all():
                    raise ValueError("Invalid playback "+action)
                if error.max()>worst:
                    i,j = np.unravel_index(error.argmax(),error.shape)
                    worst = float(error.max())
                    peak = (action,int(k+i),int(ids[j]))
                patch = max(patch,float(error[:,palm].max()))
                squared += float((error*error).sum())
            count += len(times)
        rms = (squared/(count*len(ids)))**.5
        print(name,count,"ticks",len(ids),"vertices",f"rms {rms:.5f} mm, max {worst:.5f} mm at {peak}, contour max {patch:.5f} mm")
        if count!=info[name]["ticks"] or worst>info[name]["maxMM"]+.001 or rms>info[name]["rmsMM"]+.001:
            raise ValueError("Different error from the archived fit at "+name)
        if edge is not None:
            edge.summary(name,revised)
        total += count*len(ids)
    if channels:
        raise ValueError("Unchecked hand weights")
    print("Checked",total,"wrist-space positions")


def check(source,script):
    target = STAGE if options.candidate else SOURCE
    review(target)
    if source!=digest(target) or digest(Path(__file__))!=script:
        raise RuntimeError("Hand data or check changed during review")


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--candidate",action="store_true")
    options=parser.parse_args()
    file = STAGE if options.candidate else SOURCE
    sys.exit(record("tracks",[digest(file),digest(Path(__file__))],check))
