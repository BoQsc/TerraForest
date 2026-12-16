# SPDX-License-Identifier: 0BSD
"""Decode exact M2 actor inputs and movement boundaries. Never compare formatted floats."""
from dataclasses import dataclass
import hashlib
import json
import math
import struct
from typing import NamedTuple

import analyze_fixed_simulation as fixed

require = fixed.require
COUNT, TICKS = 12, 288
LENGTH = COUNT + TICKS*(4*COUNT+1)
HEADER = struct.Struct('<4i')
GLOBAL = struct.Struct('<5d3f')
CONTACTS = struct.Struct('<ii')
BASE = ('position', 'velocity', 'rotation', 'floor_normal', 'behavior_goal',
        'navigation_target', 'crowd_steering')
VECTORS = (*BASE, 'global_position', 'basis_x', 'basis_y', 'basis_z',
           'real_velocity', 'last_motion', 'position_delta')
MOTION = 12*len(VECTORS) + 16 + 16
STEP = (1/60, struct.unpack('<f', struct.pack('<f', 1/60))[0])
SIZE = (MOTION+48, MOTION+12, MOTION+160, MOTION+1, GLOBAL.size, None)
REGISTRATION = struct.Struct('<12d')
PHASES = ('spawn', 'prepared', 'input', 'return', 'world', 'actor')
SPAWN, PREPARED, INPUT, RETURN, WORLD, ACTOR = range(len(PHASES))


def stream(lines, full):
    meta = json.loads(fixed.one(lines, 'ACTOR_BYTES'))
    require(meta['version'] == 1 and meta['ticks'] == TICKS and meta['actors'] == COUNT
            and meta['records'] == LENGTH and meta['full'] is full
            and 0 < meta['length'] <= 6*2**20 and 0 < meta['packed'] <= 2*2**20,
            'Invalid witness schema or size')
    registration = meta['registration']
    require(len(registration) == COUNT and len({int(i) for i, _ in registration}) == COUNT
            and all(0 < int(i) < 2**64 and len(values) == 2*REGISTRATION.size and
                    all(math.isfinite(v) for v in REGISTRATION.unpack(bytes.fromhex(values)))
                    for i, values in registration), 'Invalid registration evidence')
    total, parts = 0, []
    for line in lines:
        if line.startswith('ACTOR_CHUNK '):
            _, offset, value = line.split(' ')
            require(0 < len(value) <= 8192 and int(offset) == total and total < 3*2**20,
                    'Lost, repeated or excessive actor chunk')
            total += len(value)
            parts.append(value)
    encoded = ''.join(parts)
    require(3*(total//4) - (len(encoded)-len(encoded.rstrip('='))) == meta['packed'],
            'Actor compressed length')
    data = fixed.unpack(dict(sha256=meta['sha256'], data=encoded), 'data', 2*2**20, meta['length'])
    require(len(data) == meta['length'], 'Truncated actor evidence')
    return meta, data


class Reader:
    def __init__(self, data):
        self.data = data
        self.offset = 0

    def take(self, phase, tick, slot=None):
        require(self.offset+HEADER.size <= len(self.data), 'Missing actor header')
        kind, when, index, length = HEADER.unpack_from(self.data, self.offset)
        self.offset += HEADER.size
        end = self.offset+length
        require(phase == kind and tick == when and (slot is None or index == slot)
                and (kind == WORLD or 0 <= index < COUNT), 'Actor stage, tick or identity mismatch')
        require(0 < length <= 4096 and end <= len(self.data)
                and (SIZE[kind] is None or length == SIZE[kind]), 'Actor record length')
        result = self.data[self.offset:end]
        self.offset = end
        return index, result


def actor_layout(raw):
    require(len(raw) >= 103, 'Incomplete actor state')
    grounded, n = CONTACTS.unpack_from(raw)
    require(grounded in (0, 1) and 0 <= n <= 64, 'Invalid floor flag or slide count')
    vectors = 8+4*n
    strings = vectors+12*(len(BASE)+2*n)
    require(strings+11 <= len(raw) and raw[-9] == 10 and raw[strings:-9].count(b'|') == 2
            and b'\n' not in raw[strings:-9], 'Missing actor state or clip')
    require(all(-2 <= v[0] < COUNT for v in struct.iter_unpack('<i', raw[8:vectors])),
            'Unknown slide peer')
    raw[strings:-9].decode('utf-8')
    require(math.isfinite(struct.unpack_from('<d', raw, len(raw)-8)[0]), 'Invalid animation position')
    return n, vectors, strings


@dataclass
class Frame:
    tick: int
    prepared: tuple
    inputs: tuple
    returns: tuple
    order: tuple
    world: bytes
    actors: tuple

    def parts(self, phase):
        return {PREPARED: self.prepared, INPUT: self.inputs, RETURN: self.returns,
                WORLD: (self.world,), ACTOR: self.actors}[phase]

    def canonical(self):
        return self.world+b''.join(self.actors)


@dataclass
class Witness:
    spawn: tuple
    frames: dict
    digests: tuple

    def at(self, tick, phase, slot):
        if phase == SPAWN:
            require(tick == min(self.frames)-1 and 0 <= slot < COUNT, 'Wrong spawn location')
            return self.spawn[slot]
        require(tick in self.frames and (slot == -1 if phase == WORLD else 0 <= slot < COUNT),
                'Unknown actor tick or slot')
        return self.frames[tick].parts(phase)[slot]


def read_frame(reader, row):
    t = row['tick']
    prepared = tuple(reader.take(PREPARED, t, i)[1] for i in range(COUNT))
    entries, exits = [None]*COUNT, [None]*COUNT
    order = []
    for _ in range(COUNT):
        slot, buf = reader.take(INPUT, t)
        require(entries[slot] is None and struct.unpack_from('<d', buf, MOTION+60)[0] in STEP,
                'Duplicate integration or changed delta')
        order.append(slot)
        entries[slot] = buf
        exits[slot] = reader.take(RETURN, t, slot)[1]
        require(exits[slot][-1] <= 1, 'Invalid movement result')
    _, world = reader.take(WORLD, t, row['frame'])
    damage, routes, scans, rays, sweeps, *_ = GLOBAL.unpack(world)
    require((routes, scans, rays, sweeps) == tuple(row[k] for k in ('routes','scans','rays','sweeps'))
            and math.isfinite(damage) and abs(damage*1000-row['damage_milli']) <= .500001
            and all(p[-12:] == world[-12:] for p in prepared), 'Witness and original world counts disagree')
    actors = tuple(reader.take(ACTOR, t, i)[1] for i in range(COUNT))
    require(sum(actor_layout(buf)[0] for buf in actors) == row['contacts'],
            'Witness and original contact counts disagree')
    return Frame(t, prepared, tuple(entries), tuple(exits), tuple(order), world, actors)


def decode(raw, rows, hashes):
    require(len(rows) == TICKS and len(hashes) == TICKS//32, 'Incomplete actor prefix')
    reader = Reader(raw)
    first = rows[0]['tick']
    spawn = tuple(reader.take(SPAWN, first-1, i)[1] for i in range(COUNT))
    frames, digests = {}, []
    block = hashlib.sha256()
    for i, row in enumerate(rows):
        require(row['tick'] == first+i and row['index'] == i and row['residents'] == COUNT,
                'Missing or reordered actor step')
        frame = read_frame(reader, row)
        frames[frame.tick] = frame
        block.update(frame.canonical())
        if i%32 == 31:
            signature = block.hexdigest()
            require(hashes[i//32][0] == i and signature == hashes[i//32][1],
                    'Actor bytes do not regenerate the original block digest')
            digests.append(signature)
            block = hashlib.sha256()
    require(reader.offset == len(raw), 'Trailing actor records')
    return Witness(spawn, frames, tuple(digests))


class Field(NamedTuple):
    kind: str
    bits: bytes

    def value(self):
        if self.kind == 'text':
            return self.bits.decode('utf-8')
        return struct.unpack('<'+self.kind, self.bits)[0]

    def show(self):
        value = self.value()
        if self.kind == 'text':
            return value or '(empty)'
        if self.kind in ('f', 'd'):
            return format(value, '.9g' if self.kind == 'f' else '.17g')
        return str(value)

    def word(self):
        return '0x'+self.bits[::-1].hex() if self.kind != 'text' else self.bits.hex()


def fields(phase, raw):
    """Keep scalar names in serialization order. Equal numeric values may have different bits."""
    values = {}
    pos = 0

    def take(name, kind):
        nonlocal pos
        end = pos+struct.calcsize('<'+kind)
        require(end <= len(raw), 'Incomplete scalar')
        values[name] = Field(kind, raw[pos:end])
        pos = end

    def vectors(names):
        for name in names:
            for axis in 'xyz':
                take(name+'.'+axis, 'f')

    if phase == WORLD:
        for name in ('damage','routes','scans','rays','sweeps'):
            take(name, 'd')
        vectors(('player',))
    elif phase == ACTOR:
        n, _, strings = actor_layout(raw)
        take('grounded', 'i')
        take('slides', 'i')
        for i in range(n):
            take(f'hit[{i}].peer', 'i')
        vectors(BASE)
        for i in range(n):
            vectors((f'hit[{i}].normal', f'hit[{i}].point'))
        require(pos == strings, 'Bad vector boundary')
        for name, value in zip(('state', 'awareness', 'clip'), raw[strings:-9].split(b'|'), strict=True):
            values[name] = Field('text', value)
        pos = len(raw)-8
        take('animation_time', 'd')
    else:
        vectors(VECTORS)
        for name in ('grounded', 'slides', 'wall', 'ceiling'):
            take(name, 'i')
        take('animation_time', 'd')
        take('animation_scale', 'd')
        if phase == SPAWN:
            for name in ('angle', 'cos', 'sin'):
                take(name, 'd')
            vectors(('player', 'requested'))
        elif phase == PREPARED:
            vectors(('player',))
        elif phase == INPUT:
            vectors(('offset', 'unit', 'steered', 'heading', 'yaw_basis_z'))
            for name in ('delta', 'prior_yaw', 'heading_angle', 'turn_fraction', 'predicted_yaw'):
                take(name, 'd')
            vectors(('free_motion', 'free_position'))
            for name in ('alignment', 'speed_factor', 'base_speed'):
                take(name, 'd')
            vectors(('unguarded_velocity',))
        elif phase == RETURN:
            take('stepped', 'B')
        else:
            raise ValueError('Unknown actor phase')
    require(pos == len(raw), 'Unconsumed state fields')
    return values


def changes(phase, left, right):
    if left == right:
        return {}
    a, b = fields(phase, left), fields(phase, right)
    return {k: (a.get(k), b.get(k)) for k in dict.fromkeys((*a,*b)) if a.get(k) != b.get(k)}


def distance(a, b):
    """Representable steps between two finite values, with the two signed zeros coalesced."""
    if not a or not b or a.kind != b.kind or a.kind not in ('f','d'):
        return None
    if not math.isfinite(a.value()) or not math.isfinite(b.value()):
        return None
    def ordinal(v):
        word = int.from_bytes(v.bits, 'little')
        sign = 1 << (len(v.bits)*8-1)
        return sign-word if word & sign else word
    return abs(ordinal(a)-ordinal(b))


def first_change(left, right, phase):
    require(left.frames.keys() == right.frames.keys(), 'Unaligned witnesses')
    if phase == SPAWN:
        ticks = [min(left.frames)-1]
    else:
        ticks = sorted(left.frames)
    for tick in ticks:
        a = left.spawn if phase == SPAWN else left.frames[tick].parts(phase)
        b = right.spawn if phase == SPAWN else right.frames[tick].parts(phase)
        for i, (x, y) in enumerate(zip(a, b, strict=True)):
            if x != y:
                changed = changes(phase, x, y)
                require(changed, 'Different record without a scalar witness')
                key = next(iter(changed))
                return tick, -1 if phase == WORLD else i, key, *changed[key]
    return None


def moved(left, right):
    """First unequal actor boundary in recorded integration order, including callbacks."""
    require(left.frames.keys() == right.frames.keys(), 'Unaligned witnesses')
    for tick in sorted(left.frames):
        a, b = left.frames[tick], right.frames[tick]
        require(a.order == b.order, 'Actor execution order changed')
        for slot in a.order:
            for phase in (INPUT, RETURN):
                x, y = a.parts(phase)[slot], b.parts(phase)[slot]
                if x != y:
                    changed = changes(phase, x, y)
                    return tick, slot, phase, changed
    return None


def first_byte(a, b):
    """Common prefix length of two unequal byte sequences, including a strict prefix."""
    require(a != b, 'No byte difference')
    return next((i for i, (x, y) in enumerate(zip(a, b)) if x != y), min(len(a), len(b)))


def byte_location(left, right):
    """The first byte that breaks a historical 32-step SHA-256, with zero-based offsets."""
    require(left.frames.keys() == right.frames.keys(), 'Unaligned witnesses')
    block_offset = 0
    for i, tick in enumerate(sorted(left.frames)):
        if not i%32:
            block_offset = 0
        a, b = left.frames[tick], right.frames[tick]
        frame_offset = 0
        for slot, (x, y) in enumerate(zip((a.world, *a.actors), (b.world, *b.actors), strict=True), -1):
            if x != y:
                n = first_byte(x, y)
                require(a.canonical() != b.canonical() and
                        first_byte(a.canonical(), b.canonical()) == frame_offset+n,
                        'Different actor boundaries with an ambiguous first byte')
                return tick, slot, n, frame_offset+n, block_offset+frame_offset+n
            frame_offset += len(x)
        block_offset += frame_offset
    return None


def f32(n):
    return struct.unpack('<f', struct.pack('<f', n))[0]


def unit(vector):
    """Match the recorded single-precision vector operations, including their rounding order."""
    x,y,z = vector
    squared = f32(f32(f32(x*x)+f32(y*y))+f32(z*z))
    if not squared:
        return (0.,0.,0.)
    length = f32(math.sqrt(squared))
    return tuple(f32(v/length) for v in vector)


def steering(values, basis_zz):
    """Isolate the horizontal facing term. No navigation, guard, world query or actor mutation."""
    forward = unit((values['basis_z.x'].value(),0.,basis_zz.value()))
    heading = unit(tuple(values['heading.'+axis].value() for axis in 'xyz'))
    x,y,z = (f32(a*b) for a,b in zip(forward,heading,strict=True))
    dot = f32(f32(x+y)+z)
    factor = min(1., max(0., (dot+0.15)/1.15))
    speed = f32(values['base_speed'].value()*factor)
    return struct.pack('<d', dot), struct.pack('<d', factor), struct.pack('<3f', *(h*speed for h in heading))


def check_steering(values):
    outputs = steering(values, values['basis_z.z'])
    velocity = b''.join(values['unguarded_velocity.'+c].bits for c in 'xyz')
    require(outputs == (values['alignment'].bits, values['speed_factor'].bits, velocity),
            'Offline arithmetic does not match the collected steering expression')
    return outputs


def same_yaw(left, right):
    """Count all paired inputs with identical yaw. Change one operand only in the offline replay."""
    require(left.frames.keys() == right.frames.keys(), 'Unaligned steering frames')
    same = n = 0
    witnesses = []
    for tick in sorted(left.frames):
        for slot, raw in enumerate(zip(left.frames[tick].inputs,right.frames[tick].inputs,strict=True)):
            x,y = (fields(INPUT, buf) for buf in raw)
            a,b = check_steering(x),check_steering(y)
            n += 1
            if x['rotation.y'] != y['rotation.y']:
                continue
            same += 1
            if x['yaw_basis_z.z'] == y['yaw_basis_z.z']:
                continue
            # This tests the single-angle basis independently of accumulated scale.
            common = ('basis_z.x','basis_z.y','base_speed','heading.x','heading.y','heading.z')
            require(all(x[k] == y[k] for k in common), 'Confounded steering replay')
            require(steering(x,y['basis_z.z']) == b and steering(y,x['basis_z.z']) == a,
                    'One-element exchange did not reproduce both results')
            for values, (_,_,velocity) in ((x,a),(y,b)):
                require(velocity[:4] == values['velocity.x'].bits and velocity[8:] == values['velocity.z'].bits,
                        'Guarded or unrelated velocity in the selected example')
            witnesses.append((tick,slot,a[-1]!=b[-1]))
    return n,same,witnesses


def spawn_math(left, right):
    """Verify the unrounded angle and recorded horizontal placement, independent of the body."""
    changed = []
    for i, records in enumerate(zip(left.spawn,right.spawn,strict=True)):
        x,y = (fields(SPAWN, raw) for raw in records)
        require(x['angle'] == y['angle'] and all(x['player.'+c] == y['player.'+c] for c in 'xyz'),
                'Changed spawn geometry')
        for axis, key in (('x','cos'),('z','sin')):
            for v in (x,y):
                target = v['player.'+axis].value()+f32(v[key].value()*3.)
                require(struct.pack('<f',target) == v['requested.'+axis].bits == v['position.'+axis].bits,
                        'Recorded horizontal spawn differs from the requested value')
            if x[key] != y[key]:
                changed.append((i,key,axis,x['position.'+axis] != y['position.'+axis]))
    return changed
