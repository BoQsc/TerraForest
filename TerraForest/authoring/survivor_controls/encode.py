# SPDX-License-Identifier: 0BSD
"""Encode the isolated studio preview on pipes. No images or scratch on disk."""
import struct
import subprocess
import sys


def receive(size):
    data = sys.stdin.buffer.read(size)
    if len(data) != size:
        raise EOFError('Short frame')
    return data


def number():
    return struct.unpack('<I', receive(4))[0]


def run():
    frames = number()
    items = '--handling' in sys.argv
    if not 1 <= frames <= (1850 if items else 720):
        raise ValueError('Invalid frame count')
    stream = bytearray()
    for _ in range(frames):
        length = number()
        if not 0 < length < 1024**2:
            raise ValueError('Invalid JPEG size')
        stream.extend(receive(length))
    for rate in ((780, 640, 490, 380) if items else (1850, 1200, 800, 520)):
        result = subprocess.run(
            ['ffmpeg', '-v', 'error', '-f', 'image2pipe', '-framerate', '20' if items else '30',
             '-vcodec', 'mjpeg', '-i', 'pipe:0', '-an', '-filter_threads', '2',
             '-vf', 'scale=in_range=full:out_range=tv,format=yuv420p',
             '-c:v', 'libx264', '-threads', '3', '-preset', 'medium', '-crf', '17',
             '-maxrate', f'{rate}k', '-bufsize', f'{rate}k', '-g', '60',
             '-movflags', 'frag_keyframe+empty_moov+default_base_moof',
             '-f', 'mp4', 'pipe:1'], check=False, input=stream, capture_output=True)
        if result.returncode:
            raise ValueError(result.stderr[:512].decode(errors='replace'))
        if 32 < len(result.stdout) <= (5500 if items else 2190) * 1024:
            return result.stdout
    raise ValueError("Clip exceeds preview allowance")


if __name__ == '__main__':
    try:
        output = run()
    except Exception as error:
        output = str(error).encode()[:700]
    sys.stdout.buffer.write(struct.pack('<I', len(output)))
    sys.stdout.buffer.write(output)
