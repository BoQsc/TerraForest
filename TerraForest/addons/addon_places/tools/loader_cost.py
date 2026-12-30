# SPDX-License-Identifier: 0BSD
"""CPU cost across all loader threads while the isolated dependency probe runs."""
import ctypes
import json
from ctypes import wintypes
import threading
import time

from windows_process_metrics import ticks


class Interval:
    def __init__(self, meter):
        self.meter = meter
        self.query = meter.kernel.QueryProcessCycleTime
        self.query.argtypes = [wintypes.HANDLE, ctypes.POINTER(ctypes.c_ulonglong)]
        self.rows = []
        self.stop = threading.Event()
        self.thread = threading.Thread(target=self.sample, daemon=True)
        self.thread.start()

    def sample(self):
        times = [wintypes.FILETIME() for _ in range(4)]
        cycles = ctypes.c_ulonglong()
        while not self.stop.wait(.01):
            before = time.time_ns()//1000
            if (not self.query(self.meter.handle,ctypes.byref(cycles))
                    or not self.meter.kernel.GetProcessTimes(self.meter.handle, *(ctypes.byref(v) for v in times))):
                break
            self.rows.append([before,time.time_ns()//1000,cycles.value,ticks(times[2])//10,ticks(times[3])//10])

    def close(self,folder):
        self.stop.set()
        self.thread.join()
        # The warm-up and closing frames give the asynchronous monitor
        # complete samples on both sides of the actual texture wave.
        data = json.loads((folder/"results.json").read_bytes())
        start, end = data["cpu_window"]
        result = bounds(self.rows,start,end)
        # Keep the whole interval and coarse phase bounds. Some generation
        # stages finish inside one poll. Never invent individual CPU values
        # for them or add overlapping bounds together.
        if data.get("mode")=="validate":
            stages = sorted((v[0], k) for k,v in data["stages"].items())
            result["transitions"] = transitions(self.rows,start,end,stages)
        elif data.get("mode")=="inputio" and data.get("rows"):
            result["waves"] = wave_bounds(self.rows,start,end,data["rows"])
        elif data.get("mode")=="inputio":
            result["transitions"] = inputs(self.rows,start,end,data["authoring_us"])
        return result


def wave_bounds(rows,start,end,series):
    if "".join(w["arm"] for w in series)!="AA"+"ABBA"*3:
        raise ValueError("Missing or reordered input pair")
    result=[]
    left=start
    for wave in series:
        a,b=wave["window"]
        if not left<=a<b<=end or not wave["ok"] or not 0<wave["render_cycles"]<=wave["thread_cycles"]:
            raise ValueError("Invalid input pair")
        result.append(bounds(rows,a,b))
        left=b
    return result


def inputs(rows,start,end,duration):
    """Separate cold model loading from texture work concurrent with LOD generation."""
    if not 0 < duration < end-start:
        raise ValueError("Invalid model preparation timing")
    split = start+duration
    return {name: bounds(rows,a,b) for name,a,b in
            (("models",start,split),("overlap",split,end))}


def transitions(rows,start,end,stages):
    readings = {}
    left = start
    for offset, label in [*stages,(end-start,"shutdown")]:
        right = start+offset
        if not start<=right<=end+75000 or not isinstance(label,str) or label in readings:
            raise ValueError("Invalid generation phase")
        right = min(right,end)
        if right-left<150000 and label!="shutdown":
            continue
        if right-left>=150000:
            phase = bounds(rows,left,right)
            readings[label] = {k:phase[k] for k in ("elapsed_us","cycles","cpu_us")}
            left=right
    return readings


def bounds(rows, start, end):
    if not rows or start>=end or any(x[1]>y[0] or x[0]>x[1] for x,y in zip(rows,rows[1:])):
        raise ValueError("Invalid process clock")
    outer = ([r for r in rows if r[1]<=start],[r for r in rows if r[0]>=end])
    inner = [r for r in rows if r[0]>=start and r[1]<=end]
    if not all(outer) or len(inner)<3:
        raise ValueError("Missing process CPU samples")
    before, after = outer[0][-1], outer[1][0]
    if start-before[0]>75000 or after[1]-end>75000:
        raise ValueError("Sparse process CPU samples")
    return dict(elapsed_us=end-start, samples=len(inner), edges=[before,inner[0],inner[-1],after],
                cycles=[inner[-1][2]-inner[0][2],after[2]-before[2]],
                cpu_us=[sum(inner[-1][3:])-sum(inner[0][3:]),sum(after[3:])-sum(before[3:])])
