# SPDX-License-Identifier: 0BSD
"""Encode the matched wrist inspection in memory. All source frames are from Godot."""
import json
from pathlib import Path
import struct
import subprocess
import sys
import traceback

sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"lab_survivor"))
from encode_comparison import read, text

LIMIT = 3500*1024
# Source animation, low-level headings for the player, side and time factor.
SCENES = [
    ("FP_Ready", "Open palm", "Left hand", 1),
    ("FP_Shove", "Shove", "Left hand", 2),
    ("FP_PickWide", "Pickaxe", "Sliding grip", 2),
    ("AxeChopLow", "Low axe chop", "Right hand", 2),
    ("FP_Use214", "Field manual", "Right hand", 2),
]


def encode(stream):
    shots = json.loads(read(stream))
    data = bytearray()
    n = 0
    cyan, amber, grey = "8ae6ce", "edbf89", "b3c5cd"
    filters = [
        "pad=1440:720:0:64:0x101b23", "drawbox=719:64:2:576:0x101b23:t=fill",
        "drawbox=26:20:5:25:0x"+amber+":t=fill", "drawbox=746:20:5:25:0x"+cyan+":t=fill",
        text("Previous GLB",46,15,26,amber), text("Installed GLB",766,15,26,cyan),
        text("WRIST CAMERA","692-text_w",23,16,grey), text("WRIST CAMERA","1412-text_w",23,16,grey),
        "drawbox=28:653:1384:3:0x354854:t=fill"
    ]
    for j, (shot, design) in enumerate(zip(shots, SCENES, strict=True)):
        name, length = shot
        key, title, side, multiple = design
        if key!=name or not 1<length<=200:
            raise ValueError(f"Different shot {name}")
        frames = [read(stream) for i in range(length)]
        begin = n+15
        end = begin+multiple*length
        stop = end+12
        data.extend(frames[0]*15)
        for frame in frames:
            data.extend(frame*multiple)
        data.extend(frames[-1]*12)
        span = f":enable='between(n,{n},{stop-1})'"
        filters += [
            text(f"{j+1:02} / {len(SCENES):02}",28,676,22,cyan)+span,
            text(title,149,669,30)+span,
            text(side,"720-text_w/2",674,23,grey,False)+span,
            text("REAL TIME" if multiple==1 else "HALF SPEED","1412-text_w",675,19,grey)+span,
            text("●", f"'21+1384*clip((n-{begin})/{end-begin-1},0,1)'",641,18,cyan)+span,
        ]
        n = stop
    rate = int(8*(LIMIT-64000)*60/(n+30))
    for _ in range(3):
        command = ["ffmpeg","-hide_banner","-loglevel","error","-f","image2pipe","-vcodec","mjpeg",
                   "-framerate","60","-i","pipe:0","-an","-filter_threads","2","-vf",",".join(filters),
                   "-c:v","libx264","-threads","4","-preset","medium","-crf","16","-maxrate",str(rate),
                   "-bufsize",str(rate//2),"-pix_fmt","yuv420p","-g","120","-movflags",
                   "frag_keyframe+empty_moov+default_base_moof","-f","mp4","pipe:1"]
        task = subprocess.run(command,input=data,capture_output=True,timeout=140)
        if task.returncode:
            raise ValueError(task.stderr.decode(errors="replace")[:600])
        if 32<len(task.stdout)<=LIMIT and task.stdout[4:8]==b"ftyp":
            return task.stdout
        rate = int(rate*.85)
    raise ValueError("Clip exceeds the admitted bound")


if __name__=="__main__":
    try:
        payload = encode(sys.stdin.buffer)
    except Exception:
        payload = traceback.format_exc().encode()
    sys.stdout.buffer.write(struct.pack("<I",len(payload))+payload)
