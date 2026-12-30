# SPDX-License-Identifier: 0BSD
"""Encode the isolated lab's two simultaneous panes without temporary files."""
import json
import struct
import subprocess
import sys
import traceback

LIMIT = 6144*1024
TITLES = {
    "PickWide": ("Pickaxe   /   Wide grip", "Stone"),
    "PickDiagonal": ("Pickaxe   /   Diagonal", "Stone"),
    "PickWideMiss": ("Pickaxe   /   Wide grip", "Miss"),
    "PickWideLow": ("Pickaxe   /   Wide grip", "Crouched on stone"),
    "AxeChop": ("Two-handed axe", "Wood"),
    "AxeChopStone": ("Two-handed axe", "Stone rebound"),
    "AxeChopFlesh": ("Two-handed axe", "Body contact"),
    "AxeChopLowStone": ("Two-handed axe", "Crouched on stone"),
    "ShovelDigStone": ("Shovel   /   Dig", "Stone stop"),
    "ShovelThrustSoil": ("Shovel   /   Thrust", "Soil lift"),
    "AxeChopLow": ("Two-handed axe", "Crouched on wood"),
    "ShovelDig": ("Shovel   /   Dig", "Soil"),
    "ShovelDigLow": ("Shovel   /   Dig", "Crouched on soil"),
    "ShovelThrust": ("Shovel   /   Thrust", "Body contact"),
    "Punch": ("Punch", "Body contact"),
    "Shove": ("Shove", "Body contact"),
    "Hatchet": ("Hatchet", "Chop"),
    "Hammer": ("Hammer", "Hard stop"),
    "Torch": ("Torch", "Swing"),
    "Scoop": ("Bucket", "Scoop"),
    "Use214": ("Field manual", "Open and read"),
}


def read(stream):
    n, = struct.unpack("<I", stream.read(4))
    if not 0 < n <= 1024*1024:
        raise ValueError(f"Bad frame size {n}")
    data = stream.read(n)
    if len(data) != n:
        raise ValueError("Incomplete frame")
    return data


def text(s, x, y, size, color="f4f6f7", bold=True):
    font = "segoeuib" if bold else "segoeui"
    return (f"drawtext=fontfile='C\\:/Windows/Fonts/{font}.ttf':text='{s}':"
            f"fontcolor=0x{color}:fontsize={size}:x={x}:y={y}")


def labels(first, sections):
    view = "FIRST PERSON" if first else "THIRD PERSON"
    copper, ice = "ffbe74", "78e0d4"
    out = ["pad=1440:624:0:56:0x10181f",
           "drawbox=719:56:2:480:0x10181f:t=fill",
           f"drawbox=28:18:5:21:0x{copper}:t=fill",
           f"drawbox=748:18:5:21:0x{ice}:t=fill",
           text("LIVE RUNTIME", 46, 15, 21, copper),
           text("SAVED GLB", 766, 15, 21, ice),
           text(view, "692-text_w", 18, 16, "b6c7d1"),
           text(view, "1412-text_w", 18, 16, "b6c7d1"),
           "drawbox=28:551:1384:3:0x3a4853:t=fill"]
    for number, (key, begin, start, end, stop, contact, slow) in enumerate(sections, 1):
        title, note = TITLES[key]
        if first and key in ("Punch", "Shove"):
            title += "   /   B Grounded"
        if first and key in ("Hatchet", "Torch"):
            title += "   /   Heave"
        span = f":enable='between(n,{begin},{stop-1})'"
        out.append(text(f"{number:02} / {len(sections):02}", 28, 577, 19, "adbdc8")+span)
        out.append(text(title, 146, 570, 27)+span)
        out.append(text(note, "720-text_w/2", 574, 22, "ccdce4", False)+span)
        out.append(text("HALF SPEED" if slow else "REAL TIME", "1412-text_w", 577, 18,
                        copper if slow else "adbdc8")+span)
        if contact >= 0 and key not in ("PickWideMiss", "Scoop"):
            x = round(28+1384*(contact-start)/(end-start))
            out.append(f"drawbox={x-1}:545:3:15:0x{copper}:t=fill"+span)
            out.append(text("CONTACT", "1150-text_w", 577, 18, copper)
                       +f":enable='between(n,{contact},{min(stop-1,contact+(20 if slow else 12))})'")
        cursor = f"'22+1384*clip((n-{start})/{end-start},0,1)'"
        out.append(text("●", cursor, 539, 18, ice)+span)
    return ",".join(out)


def encode(stream):
    jobs = json.loads(read(stream))
    first = jobs[0][0].startswith("FP_")
    sections = []
    data = bytearray()
    count = 0
    for name, length, mark in jobs:
        key = name.removeprefix("FP_")
        if not (key in TITLES and 2 <= length <= 200 and mark < length and first == name.startswith("FP_")):
            raise ValueError("Unexpected action")
        frames = [read(stream) for _ in range(length)]
        # Keep the source ticks intact. The slow replay repeats each pair,
        # without motion interpolation or retiming just one side.
        for repeat in ([1, 2] if key == "PickWide" else [1]):
            start = count+(24 if not count else 12)
            end = start+(length-1)*repeat
            stop = end+repeat+8
            sections.append((key, count, start, end, stop, start+mark*repeat if mark >= 0 else -1, repeat == 2))
            data.extend(frames[0]*(start-count))
            for frame in frames:
                data.extend(frame*repeat)
            data.extend(frames[-1]*8)
            count = stop
    filters = labels(first, sections)
    rate = int((LIMIT-86000)*8*60/(count+38))
    for _ in range(3):
        cmd = ["ffmpeg", "-hide_banner", "-loglevel", "error", "-f", "image2pipe", "-vcodec", "mjpeg",
               "-framerate", "60", "-i", "pipe:0", "-an", "-filter_threads", "2", "-vf", filters,
               "-c:v", "libx264", "-threads", "4", "-preset", "medium", "-crf", "16", "-maxrate", str(rate),
               "-bufsize", str(rate*3//5), "-pix_fmt", "yuv420p", "-g", "120",
               "-movflags", "frag_keyframe+empty_moov+default_base_moof", "-f", "mp4", "pipe:1"]
        task = subprocess.run(cmd, input=data, capture_output=True, timeout=160)
        if task.returncode:
            raise ValueError(task.stderr.decode(errors="replace")[:840])
        if 32 < len(task.stdout) <= LIMIT and task.stdout[4:8] == b"ftyp":
            return task.stdout
        rate = int(rate*.88)
    raise ValueError("Comparison exceeds receipt budget")


if __name__ == "__main__":
    try:
        packet = encode(sys.stdin.buffer)
    except Exception:
        packet = traceback.format_exc().encode()
    sys.stdout.buffer.write(struct.pack("<I", len(packet))+packet)
