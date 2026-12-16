# SPDX-License-Identifier: 0BSD
import base64
import struct
import unittest
import zlib

import analyze_m2_due_turn as t


class ContactTests(unittest.TestCase):
    def make_raw(self):
        names = [str(n) for n in range(15)]
        body = bytes(96)
        chunk = body * 48 * 15
        raw = chunk * 3
        packet = dict(size=len(raw), digest=t.owner.digest(raw),
                      trials=[[names, 0, (i+1) * len(chunk)] for i in range(3)])
        samples = [dict(contacts=0, states=[None]*48)] * 3
        return raw, packet, samples

    @staticmethod
    def encoded(raw):
        return ['DUE_BODIES 0 ' + base64.b64encode(zlib.compress(raw)).decode()]

    def test_exact_body_coverage_and_digest(self):
        raw, packet, samples = self.make_raw()
        lines = self.encoded(raw)
        frames = t.decode_bodies(lines, packet, samples)
        self.assertEqual(len(frames[2][47]), 15)
        self.assertRaises(ValueError, t.decode_bodies, lines, packet | dict(digest='f' * 64), samples)
        self.assertRaises(ValueError, t.decode_bodies, lines * 2, packet, samples)
        self.assertRaises(ValueError, t.decode_bodies, lines, packet, samples[:2])

    def test_report_capacity_and_bounds(self):
        raw, packet, samples = self.make_raw()
        packet['trials'][0][-1] -= 1
        self.assertRaises(ValueError, t.decode_bodies, self.encoded(raw), packet, samples)
        raw, packet, samples = self.make_raw()
        changed = raw[:92] + struct.pack('<i', 5) + raw[96:]
        packet['digest'] = t.owner.digest(changed)
        self.assertRaises(ValueError, t.decode_bodies, self.encoded(changed), packet, samples)

    def test_same_count_does_not_hide_contact_loss(self):
        def frame(contacts):
            return {'leg': (b'pose', b'velocity', b'flags', tuple(contacts))}
        ref = frame('aabc')
        test = t.changes([ref, ref, ref], [ref, frame('acab'), frame('abbc')])
        self.assertEqual(test['counts'], dict(at_limit=2, order=1, different=1))
        self.assertEqual(test['first']['different'], [2, 'leg'])
        self.assertEqual(test['ticks'], [1, 2])

    def test_transforms_use_exact_bytes(self):
        def body(x):
            return dict(hips=(struct.pack('<f', x), b'', b'', ()))
        self.assertEqual(t.changes([body(0.)], [body(-0.)])['counts'], {'transform': 1})
        self.assertRaises(ValueError, t.changes, [body(0.)], [])
        self.assertRaises(ValueError, t.changes, [body(0.)], [dict(neck=body(0.)['hips'])])


class ScheduleTests(unittest.TestCase):
    def test_cannot_borrow_after_publication_or_between_actors(self):
        rows = []
        for n in t.fixed.IDS:
            rows.append(dict(index=len(rows), action='admit', corpse=n, restore_us=200,
                             step=3199.9 if n == 44 else 1250))
            rows.append(dict(index=len(rows), action='publish', corpse=n, restore_us=500, step=3000))
        result = t.service(rows, [0, 1] * 6)
        self.assertEqual(result['margin'][44], -1999)
        self.assertEqual(result['margin'][45], 5500)
        self.assertRaises(ValueError, t.service, rows, [0, 1]*5)
        self.assertRaises(ValueError, t.service, rows, [0, 0]*6)

    def test_service_miss_is_retained(self):
        rows = [dict(index=i, action='publish', corpse=n, restore_us=751, step=2000)
                for i, n in enumerate(t.fixed.IDS)]
        result = t.service(rows, [1]*6)
        self.assertEqual(len(result['late']), 6)
        self.assertEqual(set(result['margin'].values()), {-10})
        rows[-1]['corpse'] = 44
        self.assertRaises(ValueError, t.service, rows, [1]*6)

    def test_store_pressure_and_missing_grants(self):
        packet = dict(version=1, worker_late=0,
                      pressure=[7, 1, 6, 1, 2, 1, 1, 28, 4, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0],
                      kernel=[0]*19, marks=[[0]*19 for _ in range(15)], description_reads=0, description_hits=0)
        t.check_kernel(packet, 'A')
        self.assertRaises(ValueError, t.check_kernel, packet | dict(worker_late=1), 'A')
        self.assertRaises(ValueError, t.check_kernel, packet | dict(marks=packet['marks'][:-1]), 'A')
        self.assertRaises(ValueError, t.check_kernel, packet, 'B')
        packet['pressure'][4] -= 1
        self.assertRaises(ValueError, t.check_kernel, packet, 'A')

    def test_report_requires_exact_tables(self):
        src = '<!-- turn:a -->\nok\n<!-- /turn:a -->'
        t.verify_document(src, dict(a='ok'))
        self.assertRaises(ValueError, t.verify_document, 2*src, dict(a='ok'))
        self.assertRaises(ValueError, t.verify_document, src, dict(a='bad'))


if __name__ == '__main__':
    unittest.main()
