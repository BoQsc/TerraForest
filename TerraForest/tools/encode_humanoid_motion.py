# SPDX-License-Identifier: 0BSD
"""Encode the lab's paired JPEGs in memory. Only the admitted Godot
check writes the resulting silent preview to its receipt-owned directory.
"""
import struct
import subprocess
import sys


def encode(stream, stride=False, tour=False, arms=False, drag=False, encounter=False):
    frames = bytearray()
    fps = "60" if stride else "30"
    for _ in range(360 if encounter else 803 if tour else 480 if stride or arms else 270):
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
        "-maxrate", "1450k" if encounter else "1100k" if drag else "2190k" if tour else "1740k" if stride else "1600k",
        "-bufsize", "840k" if drag else "960k" if stride else "1500k",
        "-g", fps, "-bf", "0",
        "-movflags", "frag_keyframe+empty_moov+default_base_moof",
        "-f", "mp4", "pipe:1",
    ], input=frames, stdout=subprocess.PIPE, check=True, timeout=45).stdout
    if not 0 < len(video) <= (2.5 if encounter else 8 if tour else 4 if arms else 2) * 1024 * 1024 or video[4:8] != b"ftyp":
        raise ValueError("Unexpected MP4 output")
    return video


if __name__ == "__main__":
    data = encode(sys.stdin.buffer, "--stride" in sys.argv, "--tour" in sys.argv, "--arms" in sys.argv,
                  "--drag" in sys.argv, "--encounter" in sys.argv)
    sys.stdout.buffer.write(struct.pack("<I", len(data)) + data)
