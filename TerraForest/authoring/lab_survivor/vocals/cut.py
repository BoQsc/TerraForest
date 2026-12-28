# SPDX-License-Identifier: 0BSD
"""Rebuild Zombie A's mono one-shots from the lossless performance."""
import array
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import wave

HERE = Path(__file__).resolve().parent
DEST = HERE.parents[2] / "addons/addon_character_calibration/infected/vocals"
RATE = 24000


def build():
    source = json.loads((HERE / "source.json").read_text(encoding="utf-8"))
    master = HERE / source["master"]
    if hashlib.sha256(master.read_bytes()).hexdigest() != source["master_sha256"]:
        raise ValueError("Check vocal master before rebuilding")
    raw = subprocess.check_output([
        "ffmpeg", "-v", "error", "-i", str(master), "-ac", "1", "-ar", str(RATE),
        "-af", "highpass=f=58,lowpass=f=10000", "-f", "f32le", "pipe:1",
    ])
    track = array.array("f", raw)
    if sys.byteorder == "big":
        track.byteswap()
    for name, (start, end, release) in source["edits_seconds_start_end_release"].items():
        section = track[round(start * RATE):round(end * RATE)]
        peak = max(map(abs, section))
        if peak < .001:
            raise ValueError(name)
        pcm = array.array("h")
        for i, sample in enumerate(section):
            u = min(1., i / (.006 * RATE), (len(section) - i - 1) / (release * RATE))
            pcm.append(round(28300 * (sample / peak) * u * u * (3. - 2. * u)))
        if sys.byteorder == "big":
            pcm.byteswap()
        with wave.open(str(DEST / (name + ".wav")), "wb") as stream:
            stream.setparams((1, 2, RATE, 0, "NONE", "NONE"))
            stream.writeframes(pcm.tobytes())


if __name__ == "__main__":
    build()
