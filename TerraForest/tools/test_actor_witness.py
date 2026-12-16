# SPDX-License-Identifier: 0BSD
"""Offline tests for the M2 actor witness and its exact block reconstruction."""
import base64
from dataclasses import replace
import hashlib
import json
import struct
import unittest
import zlib

import actor_witness as w


def item(phase, tick, slot, buf):
    return w.HEADER.pack(phase, tick, slot, len(buf)) + buf


def actor(peers=(), x=0., state='idle'):
    contacts = (1, len(peers), *peers)
    return (struct.pack('<'+str(len(contacts))+'i', *contacts)
            + struct.pack('<f', x)+bytes(12*(len(w.BASE)+2*len(peers))-4)
            + (state+'|quiet|clip\n').encode()+struct.pack('<d', 1/60))


def packet():
    t = 15
    contact = actor((1, -2))
    empty = actor()
    pre = bytes(w.SIZE[w.PREPARED])
    marker = w.GLOBAL.pack(0, 0, 0, 0, 0, 0, 0, 0)
    inp = bytes(w.MOTION+60)+struct.pack('<5d', 1/60, 0, 0, 0, 0)+bytes(60)
    end = bytes(w.SIZE[w.RETURN])
    data = b''.join(item(w.PREPARED, t, i, pre) for i in range(w.COUNT))
    data += b''.join(item(w.INPUT, t, i, inp)+item(w.RETURN, t, i, end) for i in reversed(range(w.COUNT)))
    data += item(w.WORLD, t, 14, marker)
    data += b''.join(item(w.ACTOR, t, i, empty if i else contact) for i in range(w.COUNT))
    row = dict(tick=t, frame=14, residents=w.COUNT, contacts=2, routes=0, scans=0,
               rays=0, sweeps=0, damage_milli=0)
    return data, row, marker+contact+empty*(w.COUNT-1)


class Decoder(unittest.TestCase):
    def test_exact_input_order(self):
        raw, row, expected = packet()
        frame = w.read_frame(w.Reader(raw), row)
        self.assertEqual(frame.canonical(), expected)
        self.assertEqual(frame.order, tuple(reversed(range(w.COUNT))))
        self.assertEqual(w.fields(w.INPUT, frame.inputs[1])['delta'].value(), 1/60)
        self.assertEqual(w.fields(w.RETURN, frame.returns[2])['stepped'].value(), 0)
        self.assertEqual(w.fields(w.WORLD, frame.world)['routes'].value(), 0)
        self.assertEqual(w.fields(w.ACTOR, frame.actors[0])['hit[1].peer'].value(), -2)
        self.assertEqual(w.fields(w.PREPARED, frame.prepared[0])['player.z'].value(), 0)
        self.assertEqual(w.fields(w.SPAWN, bytes(w.SIZE[w.SPAWN]))['angle'].value(), 0)

    def test_wrong_counts_or_player(self):
        raw, row, _ = packet()
        for key in ('contacts','sweeps','rays','routes','damage_milli','tick','frame'):
            with self.subTest(key=key), self.assertRaises(ValueError):
                w.read_frame(w.Reader(raw), dict(row, **{key: row[key]+1}))
        corrupt = bytearray(raw)
        corrupt[16+w.MOTION] = 1
        with self.assertRaises(ValueError):
            w.read_frame(w.Reader(corrupt), row)

    def test_duplicate_integration_or_pair_order(self):
        raw, row, _ = packet()
        start = w.COUNT*(w.HEADER.size+w.SIZE[w.PREPARED])
        leave = start+w.HEADER.size+w.SIZE[w.INPUT]
        for offset in (start, leave):
            bad = bytearray(raw)
            struct.pack_into('<i', bad, offset+8, 10)
            with self.assertRaises(ValueError):
                w.read_frame(w.Reader(bad), row)
        bad = bytearray(raw)
        for offset in (start,leave):
            struct.pack_into('<i',bad,offset+8,10)
        with self.assertRaisesRegex(ValueError, 'Duplicate'):
            w.read_frame(w.Reader(bad), row)

    def test_truncation_and_invalid_length(self):
        raw, row, _ = packet()
        for bad in (raw[:3], raw[:-1], raw[:12]+struct.pack('<i', -2)+raw[16:],
                    raw[:12]+struct.pack('<i', w.SIZE[w.PREPARED]+1)+raw[16:]):
            with self.assertRaises(ValueError):
                w.read_frame(w.Reader(bad), row)

    def test_exact_digest_and_no_trailing_records(self):
        one, row, canonical = packet()
        out = bytearray(b''.join(item(w.SPAWN,14,i,bytes(w.SIZE[w.SPAWN])) for i in range(w.COUNT)))
        rows = []
        for i in range(w.TICKS):
            rows.append(dict(row, tick=15+i, index=i))
            reader = w.Reader(one)
            while reader.offset<len(one):
                phase,tick,slot,_ = w.HEADER.unpack_from(one,reader.offset)
                buf = reader.take(phase,tick,slot)[1]
                out.extend(item(phase,tick+i,slot,buf))
        digest = hashlib.sha256(canonical*32).hexdigest()
        hashes = [(i, digest) for i in range(31,w.TICKS,32)]
        proof = w.decode(bytes(out), rows, hashes)
        self.assertEqual(proof.digests, (digest,)*(w.TICKS//32))
        self.assertIsNone(w.first_change(proof,proof,w.ACTOR))
        with self.assertRaisesRegex(ValueError,'Trailing'):
            w.decode(bytes(out)+b'!',rows,hashes)
        with self.assertRaisesRegex(ValueError,'digest'):
            w.decode(bytes(out),rows,[(31,'0'*64)]+hashes[1:])

    def test_stream_integrity(self):
        raw = b'x'*120
        stream = zlib.compress(raw)
        meta = dict(version=1, ticks=288, records=w.LENGTH, actors=12, full=False,
                    registration=[[str(i+1),'00'*w.REGISTRATION.size] for i in range(w.COUNT)],
                    sha256=hashlib.sha256(raw).hexdigest(), length=120, packed=len(stream))
        line = 'ACTOR_BYTES '+json.dumps(meta)
        value = base64.b64encode(stream).decode()
        pieces = ['ACTOR_CHUNK 0 '+value[:8], 'ACTOR_CHUNK 8 '+value[8:]]
        self.assertEqual(w.stream([line,*pieces],False), (meta,raw))
        for bad in ([line,pieces[1]],[line,*pieces,pieces[0]],[line,pieces[0]],
                    [line.replace(meta['sha256'],'f'*64), *pieces]):
            with self.assertRaises(ValueError):
                w.stream(bad,False)
        with self.assertRaises(ValueError):
            w.stream([line,*pieces],True)


class Boundaries(unittest.TestCase):
    def setUp(self):
        raw, row, self.canon = packet()
        self.frame = w.read_frame(w.Reader(raw), row)
        self.left = w.Witness((), {15:self.frame}, ())
        self.right = w.Witness((), {15:replace(self.frame)}, ())

    def test_input_and_return_are_interleaved_in_execution_order(self):
        self.assertIsNone(w.moved(self.left, self.right))
        f = self.right.frames[15]
        f.inputs = (struct.pack('<f', 1.) + f.inputs[0][4:], *f.inputs[1:])
        f.returns = (*f.returns[:-1], f.returns[-1][:-1]+b'\1')
        tick, slot, phase, fields = w.moved(self.left, self.right)
        self.assertEqual((tick, slot, phase, list(fields)), (15, 11, w.RETURN, ['stepped']))
        self.assertEqual(w.first_change(self.left,self.right,w.INPUT)[:3], (15,0,'position.x'))
        self.assertIsNone(w.byte_location(self.left, self.right))
        f.order = tuple(range(12))
        with self.assertRaises(ValueError):
            w.moved(self.left, self.right)

    def test_frame_and_block_byte_offsets(self):
        f = self.right.frames[15]
        f.actors = (f.actors[0],actor(x=-0.),*f.actors[2:])
        pos = w.GLOBAL.size + len(f.actors[0]) + 11
        self.assertEqual(w.byte_location(self.left, self.right), (15,1,11,pos,pos))
        self.assertEqual(w.first_byte(b'x', b'xy'),1)
        for t in (14,13,*range(12,-18,-1)):
            self.left.frames[t] = self.right.frames[t] = replace(self.frame,tick=t)
            offset = ((15-t)%32)*len(self.canon)+pos
            self.assertEqual(w.byte_location(self.left,self.right)[-1],offset)
        self.right.frames[15].world = w.GLOBAL.pack(0,0,0,0,0,-0.,0,0)
        self.assertEqual(w.byte_location(self.left, self.right)[1:3], (-1,43))

    def test_incomplete_or_unaligned_input(self):
        del self.right.frames[15]
        for op in (w.byte_location,w.moved):
            with self.assertRaises(ValueError):
                op(self.left, self.right)
        with self.assertRaises(ValueError):
            w.first_change(self.left,self.right,w.WORLD)


class Steering(unittest.TestCase):
    def test_rounding_order_and_single_basis_exchange(self):
        def scalar(v):
            return w.Field('f',struct.pack('<f',v))
        # Equal direction and speed. Only one element of the basis changes.
        x = {'basis_z.x':scalar(0.),'basis_z.z':scalar(1.),
             'heading.x':scalar(0.),'heading.y':scalar(0.),'heading.z':scalar(1.),
             'base_speed':w.Field('d',struct.pack('<d',1.25))}
        result = w.steering(x,x['basis_z.z'])
        self.assertEqual(struct.unpack('<3f',result[-1]),(0.,0.,1.25))
        self.assertEqual(struct.unpack('<3f',w.steering(x,scalar(-1.))[-1]),(0.,0.,0.))
        x.update(alignment=w.Field('d',result[0]),speed_factor=w.Field('d',result[1]))
        for k,v in zip('xyz',(0.,0.,1.25)):
            x['unguarded_velocity.'+k]=scalar(v)
        self.assertEqual(w.check_steering(x),result)
        x['unguarded_velocity.x']=scalar(-0.)
        with self.assertRaises(ValueError):
            w.check_steering(x)
        self.assertEqual(w.unit((0.,0.,0.)),(0.,0.,0.))
        self.assertEqual(w.unit((3.,0.,4.)),(w.f32(.6),0.,w.f32(.8)))

    def test_spawn_reruns_single_precision_addition(self):
        def spawn(co, pos):
            buf = bytearray(w.SIZE[w.SPAWN])
            struct.pack_into('<f', buf, 0, pos)
            struct.pack_into('<3d', buf, w.MOTION, 1.57, co, 0.)
            struct.pack_into('<f', buf, w.MOTION+36, pos)
            return w.Witness((bytes(buf),),{},())
        a,b = spawn(0.,0.),spawn(1e-16,3e-16)
        self.assertEqual(w.spawn_math(a,b),[(0,'cos','x',True)])
        with self.assertRaises(ValueError):
            w.spawn_math(a,spawn(1e-16,0.))


class Precision(unittest.TestCase):
    def test_signed_zero_and_float_steps(self):
        diff = w.changes(w.ACTOR,actor(x=-0.),actor(x=0.))
        x,y = diff['position.x']
        self.assertEqual(x.word(),'0x80000000')
        self.assertEqual(y.word(),'0x00000000')
        self.assertEqual(w.distance(x,y),0)
        for a,b,n in ((1.,1.+2**-23,1),(-1.,-1.-2**-23,1),(-2**-149,2**-149,2)):
            self.assertEqual(w.distance(*w.changes(w.ACTOR,actor(x=a),actor(x=b))['position.x']),n)
        self.assertIsNone(w.distance(x,w.Field('f',struct.pack('<f',float('inf')))))

    def test_slides_do_not_shift_other_fields(self):
        change = w.changes(w.ACTOR,actor((-1,)),actor((-1,-2)))
        self.assertIn('slides', change)
        self.assertNotIn('velocity.y', change)
        self.assertNotIn('animation_time', change)
        self.assertEqual(change['hit[1].peer'][0], None)
        reordering = w.changes(w.ACTOR,actor((-1,-2)),actor((-2,-1)))
        self.assertEqual(list(reordering), ['hit[0].peer','hit[1].peer'])
        self.assertEqual(set(w.changes(w.ACTOR,actor(),actor(state='alert'))), {'state'})

    def test_damaged_contacts(self):
        for bad in (b'',actor((-3,)),actor((12,)),actor()[:-1],actor(state='x|y')):
            with self.assertRaises(ValueError):
                w.actor_layout(bad)


if __name__ == '__main__':
    unittest.main()
