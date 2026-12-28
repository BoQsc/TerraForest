# SPDX-License-Identifier: 0BSD
"""Rebuild the post break for the calibration yard from the original PCM."""
import array
import hashlib
import json
import sys
import wave
from pathlib import Path

HERE = Path(__file__).resolve().parent
ADDONS = HERE.parents[2] / "addons"
DEST = ADDONS / "addon_character_calibration/anatomy/foley/timber_break.wav"
RATE = 48000


def sources():
    clips = {}
    hashes = json.loads((HERE / "source.json").read_text(encoding="utf-8"))["sha256"]
    for name, digest in hashes.items():
        src = HERE / name if name == "post.wav" else ADDONS / "stillwood/audio" / name
        if hashlib.sha256(src.read_bytes()).hexdigest() != digest:
            raise ValueError(f"Check the master for {name}")
        with wave.open(str(src), "rb") as stream:
            if stream.getsampwidth() != 2:
                raise ValueError(f"Expected 16-bit PCM for {name}")
            samples = array.array("h", stream.readframes(stream.getnframes()))
            if sys.byteorder == "big":
                samples.byteswap()
            clips[name] = samples, stream.getnchannels(), stream.getframerate()
    return clips


def build():
    clips = sources()
    mix = [0.] * round(1.40 * RATE)

    def layer(name, start, end, at, speed, db, attack=.003, release=.050):
        samples, channels, rate = clips[name]
        first = round(start * rate)
        dest = round(at * RATE)
        size = round((end - start) / speed * RATE)
        gain = 10 ** (db / 20) / channels
        if dest + size > len(mix) or end * rate > len(samples) // channels:
            raise ValueError(f"Edit exceeds clip or mix length for {name}")
        for i in range(size):
            pos = first + i * rate * speed / RATE
            frac = pos - int(pos)
            index = int(pos) * channels
            signal = sum(samples[j] * (1 - frac) + samples[j + channels] * frac
                         for j in range(index, index + channels))
            envelope = min(1., i / (RATE * attack), (size - 1 - i) / (RATE * release))
            mix[dest + i] += signal * gain * envelope

    # Leave the first 60 ms for the existing tool transient. The break and
    # its debris are one sound so pausing or resetting cannot orphan a timer.
    layer("post.wav", .083, 1.104, .060, .78, .5)
    layer("strike/pine-01.wav", 0., .625, .068, .64, -5.5)
    layer("work/snap-03.wav", 0., .625, .133, .71, -6.8)
    layer("work/fall-01.wav", 1.24, 2.38, .092, 1.34, -8.5, .037, .31)
    layer("work/fall-01.wav", 4.43, 5.51, .407, 1.13, 0., .04, .14)
    layer("post.wav", .285, .735, .454, .69, 4.)
    layer("work/beam-01.wav", 0., .53, .576, 1.07, -8.5)

    scale = 22400 / max(map(abs, mix))
    pcm = array.array("h", (round(sample * scale) for sample in mix))
    if sys.byteorder == "big":
        pcm.byteswap()
    with wave.open(str(DEST), "wb") as stream:
        stream.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        stream.writeframes(pcm.tobytes())


if __name__ == "__main__":
    build()
