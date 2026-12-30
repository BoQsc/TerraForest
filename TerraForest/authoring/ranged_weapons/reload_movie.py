# SPDX-License-Identifier: 0BSD
"""Encode the reload sequence inside the admitted private-desktop run.

Godot sends frame lengths and JPEG buffers over stdio. No image sequence,
scratch movie, audio download, editor import or desktop playback is needed.
"""
from pathlib import Path
import hashlib
import json
import struct
import subprocess
import sys

HERE = Path(__file__).resolve().parent
FAMILY = HERE.parents[1] / 'reports/weapon_reload'
FPS = 60
COUNT = 240
# Width, height, output allowance (KiB), peak kb/s, encoder CRF.
RECIPE = (1920,1080,5050,8550,15)


def verify(movie, mode):
    w, h, cap, _, _ = RECIPE
    if not 8192 <= movie.stat().st_size <= cap*1024:
        raise ValueError('Invalid or over-budget movie')
    out = subprocess.check_output([
        'ffprobe', '-v', 'error', '-count_frames', '-show_entries',
        'stream=codec_name,width,height,nb_read_frames,avg_frame_rate,duration,sample_rate,channels',
        '-of', 'json', str(movie)], timeout=25)
    video, audio = json.loads(out)['streams']
    if (video['codec_name'], video['width'], video['height'], video['avg_frame_rate'],
        int(video['nb_read_frames'])) != ('h264', w, h, str(FPS)+'/1', COUNT):
        raise ValueError('Incomplete video')
    if (audio['codec_name'],audio['channels'],audio['sample_rate'])!=('aac',2,'48000'):
        raise ValueError('Incomplete stereo cue')
    if any(abs(float(t['duration'])-COUNT/FPS)>.002 for t in (video,audio)):
        raise ValueError('Audio/video timing')
    from array import array
    pcm = array('h',subprocess.check_output([
        'ffmpeg','-nostdin','-v','error','-i',str(movie),'-vn','-ar','48000','-ac','1',
        '-f','s16le','pipe:1'], timeout=20))
    peaks = [max(map(abs, pcm[start*480:end*480])) for start,end in ((78,109),(211,233))]
    if min(peaks)<1000 or max(map(abs,pcm[:20000]))>256:
        raise ValueError(f'Unexpected reload cue peaks {mode} {peaks}')
    return dict(video=video, audio=audio, cue_peaks=peaks, sha256=hashlib.sha256(movie.read_bytes()).hexdigest())


def encode(folder, mode):
    folder = folder.resolve(strict=True)
    if folder.parent != FAMILY.resolve(strict=True):
        raise ValueError('Outside the weapon reload review')
    receipt = json.loads((folder/'run.json').read_bytes())
    if receipt['mode'] != 'film' or receipt['model']!=mode or mode not in ('korven','voran'):
        raise ValueError('Mismatched take')
    movie = folder/(mode+'.mp4')
    width, height, cap, peak, quality = RECIPE
    cue = HERE/'audio'/('load_rifle.wav' if mode=='korven' else 'load_pistol.wav')
    data = bytearray()
    for _ in range(COUNT):
        size, = struct.unpack('<I', sys.stdin.buffer.read(4))
        if not 1000 <= size <= 800*1024:
            raise ValueError('Unexpected frame size')
        frame = sys.stdin.buffer.read(size)
        if len(frame)!=size or frame[:2]!=b'\xff\xd8' or frame[-2:]!=b'\xff\xd9':
            raise ValueError('Incomplete JPEG')
        data.extend(frame)
    # Use a normal seekable file for exact four-second audio edits and
    # widely playable H.264. Limit the muxer as well as the video VBV.
    subprocess.run([
        'ffmpeg','-nostdin','-v','error','-n','-f','mjpeg','-framerate',str(FPS),
        '-i','pipe:0','-i',str(cue),'-map','0:v:0','-map','1:a:0',
        '-af','volume=0.76,adelay=24000S:all=1,apad=whole_dur=4,atrim=0:4',
        '-vf','scale=in_range=full:out_range=tv:out_color_matrix=bt709,format=yuv420p',
        '-c:v','libx264','-preset','medium','-threads','4','-g',str(FPS),
        '-crf',str(quality),'-maxrate',str(peak)+'k','-bufsize',str(peak//3)+'k',
        '-color_primaries','bt709','-colorspace','bt709','-color_trc','bt709',
        '-c:a','aac','-b:a','160k','-movflags','+faststart',
        '-fs',str((cap-60)*1024),str(movie)], input=data, capture_output=True,
        check=True, timeout=100)
    verify(movie,mode)
    sys.stdout.buffer.write(struct.pack('<I',movie.stat().st_size))
    sys.stdout.buffer.flush()


if __name__ == '__main__':
    try:
        encode(Path(sys.argv[1]),sys.argv[2])
    except Exception as exc:
        sys.stdout.buffer.write(struct.pack('<I',0))
        sys.stdout.buffer.flush()
        print(str(exc)[:280],file=sys.stderr)
        if isinstance(exc,subprocess.CalledProcessError):
            print(str(exc.stderr)[:280],file=sys.stderr)
        raise
