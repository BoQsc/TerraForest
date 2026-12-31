# SPDX-License-Identifier: 0BSD
"""Encode the lab's paired JPEGs in memory. Only the admitted Godot
check writes the resulting preview to its receipt-owned directory.
"""
import struct
import subprocess
import sys


def encode(stream, stride=False, tour=False, arms=False, drag=False, encounter=False, stances=False):
    frames = bytearray()
    fps = "60" if stride else "30"
    for _ in range(540 if stances else 360 if encounter else 803 if tour else 480 if stride or arms else 270):
        size, = struct.unpack("<I", stream.read(4))
        if not 0 < size <= 512 * 1024:
            raise ValueError("Invalid comparison frame size")
        frame = stream.read(size)
        if len(frame) != size:
            raise ValueError("Truncated comparison frame")
        frames.extend(frame)
    video = subprocess.run([
        "ffmpeg", "-v", "error", "-f", "image2pipe", "-framerate", fps,
        "-vcodec", "mjpeg", "-i", "pipe:0", "-an", "-c:v", "libx264",
        "-threads", "3", "-preset", "medium" if stride or drag or encounter else "fast", "-crf", "17", "-pix_fmt", "yuv420p",
        "-maxrate", "870k" if stances else "1450k" if encounter else "1100k" if drag else "2190k" if tour else "1740k" if stride else "1600k",
        "-bufsize", "500k" if stances else "840k" if drag else "960k" if stride else "1500k",
        "-g", fps, "-bf", "0",
        "-movflags", "frag_keyframe+empty_moov+default_base_moof",
        "-f", "mp4", "pipe:1",
    ], input=frames, stdout=subprocess.PIPE, check=True, timeout=45).stdout
    if not 0 < len(video) <= (2160/1024 if stances else 2.5 if encounter else 8 if tour else 4 if arms else 2) * 1024 * 1024 or video[4:8] != b"ftyp":
        raise ValueError("Unexpected MP4 output")
    return video


def handling(stream):
    """Three real-time passes, then the same frames synchronized for comparison."""
    data = bytearray()
    for _ in range(540):
        size, = struct.unpack("<I", stream.read(4))
        if not 0 < size <= 512 * 1024:
            raise ValueError("Invalid handling frame")
        frame = stream.read(size)
        if len(frame) != size:
            raise ValueError("Incomplete handling frame")
        data.extend(frame)

    def label(text, x, y, size=22, color="f4f2e7"):
        return (f"drawtext=fontfile='C\\:/Windows/Fonts/segoeuib.ttf':text='{text}':"
                f"fontcolor=0x{color}:fontsize={size}:x={x}:y={y}")

    looks = (("A", "Responsive", "70e0ce"), ("B", "Grounded", "f9c775"), ("C", "Heavy", "ff9478"))
    graph = ["[0:v]split=3[v0][v1][v2]"]
    for i, (letter, name, color) in enumerate(looks):
        graph.append(f"[v{i}]trim=start_frame={180*i}:end_frame={180*(i+1)},"
                     f"setpts=PTS-STARTPTS,split=2[solo{i}][match{i}]")
        layers = ["drawbox=24:24:258:58:0x10181d@0.91:t=fill",
                  f"drawbox=24:24:5:58:0x{color}:t=fill", label(letter, 45, 37, 24, color),
                  label(name, 86, 37, 24)]
        for action, start, end in (("PUNCH", .76, 1.53), ("SHOVE", 2.41, 3.46), ("PUNCH", 4.05, 4.93)):
            when = f":enable='between(t,{start},{end})'"
            layers.extend(["drawbox=282:24:112:58:0x10181d@0.82:t=fill"+when,
                           label(action, "338-text_w/2", 40, 18, color)+when])
        graph.append(f"[solo{i}]"+",".join(layers)+f"[pass{i}]")
        graph.append(f"[match{i}]scale=720:480:flags=lanczos,crop=356:480,"
                     f"pad=360:720:2:120:0x11191d,"
                     + label(f"{letter}   {name}", "(w-text_w)/2", 64, 24, color)
                     + f",drawbox=2:116:356:4:0x{color}:t=fill[pane{i}]")
    graph.append("[pane0][pane1][pane2]hstack=inputs=3,"
                 + label("SAME INPUTS     /     PUNCH     +     SHOVE     +     PUNCH", "(w-text_w)/2", 644, 20)
                 + "[comparison]")
    graph.append("[pass0][pass1][pass2][comparison]concat=n=4:v=1:a=0,format=yuv420p[out]")
    video = subprocess.run([
        "ffmpeg", "-v", "error", "-f", "image2pipe", "-framerate", "30",
        "-vcodec", "mjpeg", "-i", "pipe:0", "-filter_complex_threads", "3",
        "-filter_complex", ";".join(graph), "-map", "[out]", "-an", "-c:v", "libx264",
        "-threads", "4", "-preset", "medium", "-crf", "17", "-maxrate", "2480k",
        "-bufsize", "1480k", "-g", "30", "-bf", "0", "-pix_fmt", "yuv420p",
        "-movflags", "frag_keyframe+empty_moov+default_base_moof",
        "-f", "mp4", "pipe:1",
    ], input=data, stdout=subprocess.PIPE, check=True, timeout=110).stdout
    if not 0 < len(video) <= 8 * 1024 * 1024 or video[4:8] != b"ftyp":
        raise ValueError("Unexpected handling MP4")
    return video


HATCHET_MOVIES = {
    # Width, height, frames, video rate, VBV size, audio rate, maximum KiB.
    "--hatchet": (1056, 704, 360, "2050k", "940k", "80k", 3456),
    "--haft": (960, 640, 360, "1370k", "600k", "80k", 2400),
    "--flow": (720, 480, 360, "422k", "185k", "64k", 768),
    "--arcs": (960, 640, 540, "1650k", "720k", "80k", 4224),
    "--rack": (1584, 352, 360, "1990k", "800k", "80k", 3328),
    "--pick-angle": (1440, 480, 150, "2660k", "800k", "96k", 1050),
    "--pick-grip": (1440, 480, 960, "2680k", "1040k", "96k", 6000),
    "--diagonal": (1440, 480, 420, "1510k", "690k", "96k", 3100),
    "--wrist": (1440, 480, 720, "1536k", "824k", "96k", 5184),
    "--shovel": (1440, 480, 420, "1170k", "550k", "96k", 2420),
    "--axe": (1440, 480, 420, "1810k", "784k", "96k", 3520),
    "--body": (1440, 480, 360, "1880k", "820k", "80k", 3008),
    "--hatchet-contact": (960, 640, 180, "1330k", "560k", "80k", 1152),
    "--hatchet-detail": (480, 320, 72, "360k", "155k", "56k", 152),
}


def hatchet_movie(stream, mode="--hatchet"):
    """Interleave MJPEG and event PCM in memory for one ffmpeg stdin."""
    width, height, frames, bitrate, buffer, audio, limit = HATCHET_MOVIES[mode]
    fps = 60 if mode in ("--pick-grip", "--pick-angle") else 30
    rate = 24000
    stride = 2 * rate // fps
    pcm = stream.read(frames * stride)
    if len(pcm) != frames * stride:
        raise ValueError("Incomplete hatchet audio")

    def chunk(tag, data):
        return tag + struct.pack("<I", len(data)) + data + bytes(len(data) % 2)

    def track(kind, codec, scale, frequency, length, sample_size, fmt):
        header = struct.pack("<4s4sIHH8I4h", kind, codec, 0, 0, 0, 0, scale, frequency,
                             0, length, 0, 0xffffffff, sample_size, 0, 0, 0, 0)
        return chunk(b"LIST", b"strl" + chunk(b"strh", header) + chunk(b"strf", fmt))

    # A short sequential AVI needs no seek table. Each video frame carries
    # exactly one frame of PCM, even across a silent section.
    main = struct.pack("<14I", 1000000 // fps, 0, 0, 0, frames, 0, 2, 0, width, height, 0, 0, 0, 0)
    bitmap = struct.pack("<IiiHH4sIiiii", 40, width, height, 1, 24, b"MJPG", width*height*3, 0, 0, 0, 0)
    wave = struct.pack("<HHIIHH", 1, 1, rate, rate*2, 2, 16)
    tracks = (track(b"vids", b"MJPG", 1, fps, frames, 0, bitmap)
              + track(b"auds", bytes(4), 2, rate*2, len(pcm)//2, 2, wave))
    header = chunk(b"LIST", b"hdrl" + chunk(b"avih", main) + tracks)
    data = bytearray(b"RIFF" + bytes(4) + b"AVI " + header + b"LIST" + bytes(4) + b"movi")
    start = len(data) - 4
    for i in range(frames):
        size, = struct.unpack("<I", stream.read(4))
        if not 0 < size <= 512 * 1024:
            raise ValueError("Invalid hatchet frame")
        frame = stream.read(size)
        if len(frame) != size:
            raise ValueError("Incomplete hatchet frame")
        data.extend(chunk(b"00dc", frame))
        data.extend(chunk(b"01wb", pcm[i*stride:(i+1)*stride]))
    struct.pack_into("<I", data, 4, len(data)-8)
    struct.pack_into("<I", data, start-4, len(data)-start)
    result = subprocess.run([
        "ffmpeg", "-v", "error", "-f", "avi", "-i", "pipe:0",
        "-c:v", "libx264", "-threads", "4", "-crf", "17", "-maxrate", bitrate,
        "-bufsize", buffer, "-g", "24" if frames == 72 else str(fps), "-bf", "0", "-pix_fmt", "yuv420p",
        # Leave room for AAC priming inside the initial silent carry.
        "-af", "atrim=start_sample=1024", "-c:a", "aac", "-b:a", audio,
        "-movflags", "frag_keyframe+empty_moov+default_base_moof",
        "-f", "mp4", "pipe:1",
    ], input=data, stdout=subprocess.PIPE, check=True, timeout=100).stdout
    if not 0 < len(result) <= limit * 1024 or result[4:8] != b"ftyp":
        raise ValueError("Unexpected hatchet MP4")
    return result


def contact(stream):
    """Mux the six-second view with the exact lab PCM triggered on each hit."""
    import base64
    pcm = stream.read(6 * 24000 * 2)
    if len(pcm) != 288000:
        raise ValueError("Incomplete contact cues")
    # Keep both inputs in memory on Windows. The four short transients fit
    # in a small AAC data URI, leaving stdin free for the MJPEG stream.
    sound = subprocess.run([
        "ffmpeg", "-v", "error", "-f", "s16le", "-ar", "24000", "-ac", "1",
        "-i", "pipe:0", "-c:a", "aac", "-b:a", "64k", "-f", "adts", "pipe:1",
    ], input=pcm, stdout=subprocess.PIPE, check=True, timeout=15).stdout
    if len(sound) > 21000:
        raise ValueError("Unexpected contact track size")
    # Remove the encoder's 1024-sample priming packet before muxing.
    first = ((sound[3] & 3) << 11) | (sound[4] << 3) | (sound[5] >> 5)
    audio = "data:audio/aac;base64," + base64.b64encode(sound[first:]).decode("ascii")
    data = bytearray()
    for _ in range(180):
        size, = struct.unpack("<I", stream.read(4))
        if not 0 < size <= 512 * 1024:
            raise ValueError("Invalid contact frame")
        frame = stream.read(size)
        if len(frame) != size:
            raise ValueError("Incomplete contact frame")
        data.extend(frame)
    video = subprocess.run([
        "ffmpeg", "-v", "error", "-f", "image2pipe", "-framerate", "30",
        "-vcodec", "mjpeg", "-i", "pipe:0", "-f", "aac", "-i", audio,
        "-map", "0:v", "-map", "1:a", "-c:v", "libx264", "-threads", "4",
        "-crf", "17", "-maxrate", "1580k", "-bufsize", "940k", "-g", "30",
        "-bf", "0", "-pix_fmt", "yuv420p", "-c:a", "copy", "-bsf:a", "aac_adtstoasc", "-t", "6",
        "-movflags", "frag_keyframe+empty_moov+default_base_moof",
        "-f", "mp4", "pipe:1",
    ], input=data, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=90)
    if video.returncode or not 0 < len(video.stdout) <= 1536 * 1024 or video.stdout[4:8] != b"ftyp":
        raise ValueError("Unexpected contact MP4")
    return video.stdout


def voice_sample(stream):
    """Encode the admitted dry voice reel, returning only bounded MP3 bytes."""
    size, = struct.unpack("<I", stream.read(4))
    if not 0 < size <= 576 * 1024 or size % 2:
        raise ValueError("Invalid voice reel size")
    pcm = stream.read(size)
    if len(pcm) != size:
        raise ValueError("Incomplete voice reel")
    result = subprocess.run([
        "ffmpeg", "-v", "error", "-f", "s16le", "-ar", "24000", "-ac", "1",
        "-i", "pipe:0", "-codec:a", "libmp3lame", "-q:a", "2", "-f", "mp3", "pipe:1",
    ], input=pcm, stdout=subprocess.PIPE, check=True, timeout=30).stdout
    if not 0 < len(result) <= 224 * 1024:
        raise ValueError("Unexpected vocal MP3 size")
    return result


if __name__ == "__main__" and sys.argv[1:] == ["--voice-sample"]:
    data = voice_sample(sys.stdin.buffer)
    sys.stdout.buffer.write(struct.pack("<I", len(data)) + data)
elif __name__ == "__main__" and len(sys.argv) == 2 and sys.argv[1] in HATCHET_MOVIES:
    data = hatchet_movie(sys.stdin.buffer, sys.argv[1])
    sys.stdout.buffer.write(struct.pack("<I", len(data)) + data)
elif __name__ == "__main__" and "--contact" in sys.argv:
    data = contact(sys.stdin.buffer)
    sys.stdout.buffer.write(struct.pack("<I", len(data)) + data)
elif __name__ == "__main__" and "--handling" in sys.argv:
    data = handling(sys.stdin.buffer)
    sys.stdout.buffer.write(struct.pack("<I", len(data)) + data)
elif __name__ == "__main__":
    data = encode(sys.stdin.buffer, "--stride" in sys.argv, "--tour" in sys.argv, "--arms" in sys.argv,
                  "--drag" in sys.argv, "--encounter" in sys.argv, "--stances" in sys.argv)
    sys.stdout.buffer.write(struct.pack("<I", len(data)) + data)
