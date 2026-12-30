# SPDX-License-Identifier: 0BSD
"""Assemble the isolated review from new CC0 performances. No system audio."""
from array import array
from pathlib import Path
import subprocess
import wave

BASE = Path(__file__).resolve().parent
RATE = 48000
LEN = 11
FPS = 24



def compose(cue):
    """Align the transients in the new performances, preserving outdoor decay."""
    seconds = 2.45 if 'load' in cue else 1.26
    buf = [0.] * (round(seconds*RATE)*2)

    def cut(source, begin, end, at, level, speed=1., fade_out=.032):
        with wave.open(str(BASE/'audio'/(source+'.wav'))) as wav:
            assert wav.getparams()[:3] == (2,2,RATE)
            wav.setpos(round(begin*RATE))
            samples = array('h',wav.readframes(round((end-begin)*RATE)))
        start = round(at*RATE)
        frames = int((len(samples)//2-1)/speed)
        for i in range(frames):
            pos = i*speed
            lo = int(pos)
            f = pos-lo
            k = 2*(start+i)
            if k<0 or k+1>=len(buf):
                continue
            fade = min(1.,i/90,(frames-i)/(fade_out*RATE))
            for ch in range(2):
                j = 2*lo+ch
                buf[k+ch] += level*fade*(samples[j]*(1-f)+samples[j+2]*f)

    if cue.startswith('sidearm'):
        speed = .961 if cue=='sidearm' else 1.018
        cut('pistol_field',.195,1.34,0.,.94,speed,.11)
        cut('pistol_steel',1.729,2.01,.018,.30,speed)
    elif cue.startswith('burst'):
        # The source performance has seven distinct attacks. Retain four
        # individual attacks per burst. Keep the final open-air return.
        attacks = [(.027,.109),(.111,.181),(.18,.256),(.256,.334),
                   (.334,.410),(.410,.484),(.484,1.23)]
        selection = [0,2,4,6] if cue=='burst' else [1,3,5,6]
        for i,index in enumerate(selection):
            onset,end = attacks[index]
            cut('rifle_auto',onset,end,i*.1,.69,.97 if i%2 else 1.,.012 if i<3 else .1)
            cut('rifle_field',.194,1.09,i*.1,.43 if i<3 else .62,.95+i*.017,.11)
    elif cue=='load_pistol':
        cut('pistol_steel',.67,1.16,.27,.68)
        cut('pistol_steel',1.52,2.15,1.41,.84,.9)
    elif cue=='load_rifle':
        cut('rifle_steel',.161,.53,.317,.93,.91)
        cut('rifle_steel',1.32,2.3,1.179,1.84,.93)
        cut('rifle_steel',.194,.47,1.749,.91,.85)
        cut('pistol_steel',1.64,2.16,1.94,.76,.76)
    else:
        raise ValueError(cue)
    peak=max(map(abs,buf))
    assert peak>4000
    gain=min(1.,29200/peak)
    return array('h',(round(i*gain) for i in buf))


def mix():
    buf=[0]*(LEN*RATE*2)
    for cue,at in [('sidearm',.484),('sidearm2',1.484),('load_pistol',2.25),
                   ('burst',5.993),('burst2',6.993),('load_rifle',7.75)]:
        data=compose(cue)
        first=2*round(at*RATE)
        for i,sample in enumerate(data):
            buf[first+i]+=sample
    assert max(map(abs,buf))<32768
    return array('h',buf).tobytes()


def review_cues():
    for cue in ('sidearm','burst','load_pistol','load_rifle'):
        with wave.open(str(BASE/'audio'/(cue+'.wav')),'wb') as out:
            out.setparams((2,2,RATE,0,'NONE',''))
            out.writeframes(compose(cue).tobytes())


def finish(folder):
    film = folder/'Clyoan-study.mp4'
    subprocess.run(['ffmpeg','-nostdin','-v','error','-n','-f','mjpeg','-framerate',str(FPS),
                    '-i',str(folder/'frames.mjpg'),'-f','s16le','-ar',str(RATE),'-ac','2','-i','pipe:0',
                    '-c:v','libx264','-threads','3','-preset','medium','-crf','17','-maxrate','950k',
                    '-bufsize','950k','-pix_fmt','yuv420p','-c:a','aac','-b:a','128k',
                    '-movflags','+faststart',str(film)],input=mix(),check=True,timeout=60)
    if film.stat().st_size>1800*1024:
        raise ValueError('Review exceeds the movie allocation')
    frames = subprocess.check_output(['ffprobe','-v','error','-select_streams','v:0',
                '-show_entries','stream=nb_frames','-of','csv=p=0',str(film)])
    if int(frames)!=LEN*FPS:
        raise ValueError('Unexpected frame count')
