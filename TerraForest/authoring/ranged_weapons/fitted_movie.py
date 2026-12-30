# SPDX-License-Identifier: 0BSD
"""Encode the isolated pose review and check the actual decoded frame count."""
import json
import subprocess
import struct
import sys
from pathlib import Path


def encode(folder):
    movie = folder / 'fitted-hands.mp4'
    subprocess.run([
        'ffmpeg', '-nostdin', '-v', 'error', '-f', 'mjpeg', '-framerate', '24',
        '-i', str(folder / 'frames.mjpg'), '-an', '-c:v', 'libx264', '-threads', '3',
        '-pix_fmt', 'yuv420p', '-crf', '17', '-maxrate', '1030k', '-bufsize', '800k',
        '-movflags', '+faststart', str(movie)
    ], check=True, timeout=100)
    verify(movie)


def verify(movie):
    info = subprocess.check_output([
        'ffprobe', '-v', 'error', '-count_frames', '-select_streams', 'v:0',
        '-show_entries', 'stream=width,height,nb_read_frames,avg_frame_rate',
        '-of', 'json', str(movie)
    ], timeout=30)
    stream, = json.loads(info)['streams']
    if (stream['width'], stream['height'], stream['avg_frame_rate'],
            int(stream['nb_read_frames'])) != (800, 450, '24/1', 264):
        raise ValueError(f'Unexpected fitted review stream {stream}')


def compact(folder, replay=False):
    """Use a length-prefixed pipe to keep intermediate frames off disk."""
    stream = sys.stdin.buffer
    frames = bytearray()
    for _ in range(264):
        length, = struct.unpack('<I', stream.read(4))
        if not 0 < length <= 18 * 1024:
            raise ValueError('Invalid JPEG size')
        data = stream.read(length)
        if len(data) != length:
            raise ValueError('Incomplete frame')
        frames.extend(data)
    binary = subprocess.check_output([
        'ffmpeg', '-v', 'error', '-f', 'mjpeg', '-framerate', '24',
        '-i', 'pipe:0', '-an', '-c:v', 'libx264', '-threads', '3',
        '-preset', 'slow', '-pix_fmt', 'yuv420p', '-crf', '21' if replay else '19',
        '-maxrate', '171k' if replay else '345k', '-bufsize', '122k' if replay else '285k', '-movflags',
        'frag_keyframe+empty_moov+default_base_moof', '-g', '24', '-bf', '0',
        '-f', 'mp4', 'pipe:1'
    ], input=frames, timeout=60)
    if len(binary) > (280 if replay else 525) * 1024:
        raise ValueError('Review exceeds plan')
    path = folder / 'fitted-hands.mp4'
    with path.open('xb') as f:
        f.write(binary)
    verify(path)
    sys.stdout.buffer.write(struct.pack('<I', len(binary)))
    sys.stdout.buffer.flush()


if __name__ == '__main__':
    compact(Path(sys.argv[1]), 'replay' in sys.argv[2:])
