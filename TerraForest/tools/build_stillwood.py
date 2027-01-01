# SPDX-License-Identifier: 0BSD
"""Rebuild Stillwood from reviewed cut points. Only Python and FFmpeg are needed."""
import argparse
import array
import hashlib
import io
import json
import math
from pathlib import Path
import subprocess
import wave

ROOT = Path(__file__).resolve().parents[1]
EDIT = ROOT / "authoring/stillwood"
BANK = ROOT / "addons/stillwood"
RATE = 32000
INDEX = BANK / "cues.module.json"


def digest(data):
    return hashlib.sha256(data).hexdigest()


def ff(args, data=None):
    return subprocess.check_output(["ffmpeg", "-v", "error", "-nostdin", *args], input=data)


def wave_file(pcm, rate=RATE, channels=1):
    buf = io.BytesIO()
    with wave.open(buf, "wb") as w:
        w.setparams((channels, 2, rate, 0, "NONE", "NONE"))
        w.writeframes(pcm)
    return buf.getvalue()


def normalize(samples, channels, loop=False):
    # Shape the whole contact rather than normalizing only its sharpest frame.
    pk = max(abs(x) for x in samples)
    if pk < 0.0002:
        raise ValueError("No useful signal in selection")
    span = RATE * channels // 10
    rms = max(math.sqrt(sum(x*x for x in samples[i:i+span])/span)
              for i in range(0, len(samples), span//2))
    target = .114 if loop else .192
    drive = min(1.7/pk, target/max(.00001, rms))
    return array.array("h", (round(28200*math.tanh(s*drive)) for s in samples)).tobytes()


def rotate_loop(a, channels):
    # Play the middle, then overlap the end with the beginning. After the
    # overlap the next frame is the original successor of its final sample.
    n = min(RATE*3//4, len(a)//channels//4)
    head = n*channels
    result = a[head:-head]
    for i in range(n):
        rad = i*math.pi/(2*(n-1))
        for c in range(channels):
            j = i*channels+c
            result.append(a[j-head]*math.cos(rad)+a[j]*math.sin(rad))
    return result


def selection(master, region, speed, stereo):
    # Keep a little material detail under the boot impact in the same voice.
    # Both cuts have their own fades and level matching, before the 2:1 mix.
    if "+" in region:
        impact, texture = region.split("+")
        layers = []
        for cut in (impact, texture):
            with wave.open(io.BytesIO(selection(master, cut, speed, stereo))) as w:
                layers.append(array.array("h", w.readframes(w.getnframes())))
        samples = array.array("h", (round((2*x+y)/3) for x,y in zip(*layers, strict=True)))
        return wave_file(samples.tobytes())
    loop = region.startswith("loop:")
    a,b = map(int, region.removeprefix("loop:").split("-"))
    channels = 2 if stereo else 1
    assert 0 <= a < b and b*480*4 <= len(master)
    pcm = master[a*480*4:b*480*4]
    duration = (b-a)*.01/speed
    filters = ["highpass=f=32", f"asetrate={round(48000*speed)}", f"aresample={RATE}"]
    if not loop:
        fade = min(.086, duration*.24)
        filters.extend(["afade=t=in:d=0.005",f"afade=t=out:st={duration-fade}:d={fade}"])
    raw = ff(["-f","s16le","-ar","48000","-ac","2","-i","pipe:0","-ac",str(channels),
              "-af",",".join(filters),"-f","f32le","pipe:1"],pcm)
    values = array.array("f",raw)
    if loop:
        values = rotate_loop(values,channels)
    samples = normalize(values,channels,loop)
    if not loop:
        return wave_file(samples)
    # A serial keyed to the master makes the Vorbis files reproducible.
    return ff(["-f","s16le","-ar",str(RATE),"-ac",str(channels),"-i","pipe:0",
               "-fflags","+bitexact","-flags:a","+bitexact","-c:a","libvorbis",
               "-serial_offset",str(int(digest(samples)[:7],16)),"-q:a","6","-f","ogg","pipe:1"],samples)


def build(check):
    sources = json.loads((EDIT/"sources.json").read_text(encoding="utf-8"))["inputs"]
    last = None
    data = b""

    def decode(name):
        nonlocal last, data
        if name != last:
            item = sources[name]
            path = EDIT/item["source"]
            assert digest(path.read_bytes()) == item["flac_sha256"], name
            data = ff(["-i",str(path),"-ar","48000","-ac","2","-f","s16le","pipe:1"])
            last = name
        return data

    def write(path, blob):
        if path.exists() and path.read_bytes() == blob:
            return
        if check:
            raise ValueError(f"Stale {path}")
        path.parent.mkdir(parents=True,exist_ok=True)
        path.write_bytes(blob)

    cues = {}
    files = {}

    def add(key, origin, gain, radius, loop, variants, rendered=None):
        assert key not in cues and variants
        folder = key.split("/")[0]
        bus = {"gun":"Weapons","air":"Ambience","infected":"Voices","body":"Voices","kit":"UI"}.get(folder,"Effects")
        priority = {"air":10,"carry":20,"sole":40,"infected":75,"fight":85,"gun":90}.get(folder,55)
        if key in ("work/fall","work/chop"):
            priority = 95
        names = []
        for i,blob in enumerate(variants,1):
            suffix = "ogg" if loop else "wav"
            name = rendered or f"audio/{key}-{i:02}.{suffix}"
            write(BANK/name,blob)
            names.append(name)
            files[name] = digest(blob)
        cues[key] = dict(source=origin, bus=bus, db=gain, reach=radius, loop=loop,
                         priority=priority, files=names)

    for line in (EDIT/"edits.txt").read_text(encoding="utf-8").splitlines():
        if not line.strip() or line.startswith("#"):
            continue
        key,name,gain,radius,speed,*cuts = line.split()
        if speed == "rendered":
            # The lab generates these two lossless cues at their final pitch.
            # Never time-stretch or normalize an approved waveform again.
            path, = cuts
            blob = (BANK/path).read_bytes()
            if digest(blob) != sources[name]["rendered"][path]:
                raise ValueError(f"Unapproved {path}. Check the Survivor bake and listening reference.")
            add(key,name,int(gain),int(radius),False,[blob],rendered=path)
            continue
        loop = cuts[0].startswith("loop:")
        assert not loop or len(cuts)==1
        variants = [selection(decode(name),cut,float(speed),int(radius)==0) for cut in cuts]
        add(key,name,int(gain),int(radius),loop,variants)

    master = decode("felling")
    def piece(a,b=None):
        return wave_file(master[a*192:None if b is None else b*192],48000,2)
    add("work/chop","felling",0,58,False,[piece(t-240,t+540) for t in (318,1572,2978)])
    fall = piece(3710)
    assert digest(fall)==sources["felling"]["study"]["fall_sha256"]
    add("work/fall","felling",0,135,False,[fall])
    assert len(set(files.values()))==len(files)
    actual = {p.relative_to(BANK).as_posix() for p in (BANK/"audio").rglob("*") if p.suffix in (".wav",".ogg")}
    if actual != set(files):
        raise ValueError(f"Unexpected media {actual.symmetric_difference(files)}")
    index = dict(format=1, name="Stillwood", license="CC0-1.0", cues=cues, sha256=files)
    write(INDEX,(json.dumps(index,indent=2)+"\n").encode())
    print(len(cues),"actions,",len(files),"unique clips,",sum((BANK/f).stat().st_size for f in files),"bytes")


if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    build(parser.parse_args().check)
