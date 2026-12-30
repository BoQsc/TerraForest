# SPDX-License-Identifier: 0BSD
"""Author the study's original CC0 effect maps. No photographic inputs."""
from math import exp, floor, hypot
from pathlib import Path
from random import Random
from struct import pack
import sys
import zlib

SIZE = 192
rng = Random(197308)
values = [[rng.uniform(-1, 1) for i in range(128)] for j in range(128)]


def noise(x, y):
    i, j = floor(x), floor(y)
    x -= i
    y -= j
    a, b = values[j % 128], values[(j + 1) % 128]
    u, v = i % 128, (i + 1) % 128
    x *= x * (3 - 2*x)
    y *= y * (3 - 2*y)
    return (a[u]*(1-x)+a[v]*x)*(1-y)+(b[u]*(1-x)+b[v]*x)*y


def turbulence(x, y):
    result = 0.
    for scale in (.63, .34, .18, .089, .042, .021):
        result += scale*noise(x, y)
        x, y = 1.77*x-1.11*y+3.1, 1.11*x+1.77*y+5.9
    return result


def clamp(a):
    return min(1., max(0., a))


def gas(x, y, side):
    # A thin, hot jet feeding cooler, turbulent gas. Side texture travels left.
    u = (.80-x)*.74 if side else x
    v = y
    w = turbulence(5*u, 6*v)
    z = turbulence(7*u+9, 6*v-3)
    p = u+.135*w
    q = v+.14*z
    if side:
        width = .048+.21*max(0., p)
        core = exp(-12*(u-.09)**2-590*(v+.022*w)**2)
        shell = exp(-4.3*(p-.31)**2-(q/width)**2)*clamp((u+.03)*14)
        veil = exp(-3.9*(u-.27)**2-11*v*v)
    else:
        core = exp(-42*(u*u+v*v))
        shell = exp(-8*p*p-12*q*q)
        veil = exp(-4.5*(u*u+v*v))
    r = hypot(x, y)
    heat = clamp(shell*(.97+1.38*w+.63*z) + 1.55*core)
    intensity = clamp(.13*veil + heat*1.35 + .16*shell)
    return (1., .39+.6*heat**.61, .095+.83*heat**1.65,
            intensity*clamp((1.-r)*7))


def smoke(x, y, seed):
    u, v = x*3+seed, y*3
    a = turbulence(u, v)
    b = turbulence(u-8., v+12.)
    cloud = turbulence(u+.93*b, v+.97*a)
    fine = turbulence(u*2.7+.9*a, v*3.1+.92*b)
    r = hypot(x+.19*b, y+.22*a)
    rim = 1.-abs(cloud*1.52+.22)
    density = clamp(.72*rim+.17*fine+.23*a-.11)
    diffuse = .54+.21*cloud-.18*y+.16*fine
    return (diffuse*.94, diffuse*.98, diffuse,
            density*clamp(1.05-r)*clamp(6.-6.*hypot(x,y)))


def chunk(tag, data):
    return pack('>I',len(data))+tag+data+pack('>I',zlib.crc32(tag+data))


def texture(function):
    raw = bytearray()
    for j in range(SIZE):
        raw.append(0)
        for i in range(SIZE):
            sample = function((i+.5)*2/SIZE-1, (j+.5)*2/SIZE-1)
            raw.extend(round(clamp(v)*255) for v in sample)
    header = pack('>IIBBBBB', SIZE, SIZE, 8, 6, 0, 0, 0)
    return (b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',header)
            +chunk(b'IDAT',zlib.compress(raw,9))+chunk(b'IEND',b''))


def main():
    directory = Path(__file__).with_name('effects')
    maps = dict(ignition=lambda x,y:gas(x,y,False), jet=lambda x,y:gas(x,y,True),
                puff=lambda x,y:smoke(x,y,7.8), drift=lambda x,y:smoke(x,y,-4.2))
    for name, function in maps.items():
        path = directory/(name+'.png')
        data = texture(function)
        if '--check' in sys.argv:
            if data!=path.read_bytes():
                raise ValueError(f'Effect map differs: {name}')
        else:
            directory.mkdir(exist_ok=True)
            path.write_bytes(data)
        print(name,len(data))


if __name__ == '__main__':
    main()
