# SPDX-License-Identifier: 0BSD
import json
from pathlib import Path
import struct
import tempfile
import unittest
from contextlib import redirect_stdout
from io import StringIO

from model_pack import ModelPack, encode, checksum, ROOT, ROW
import world_inspector


def packet(asset, xyz, payload):
    body = b'TFSI\x01\0\0\0' + struct.pack('<II', len(asset), len(payload) // 56) + asset + payload
    region = b'TFMR\x01\0\0\0' + struct.pack('<iiiI', *xyz, len(body) + 32) + body + checksum(body)
    return region + checksum(region)


class ModelPackTests(unittest.TestCase):
    def setUp(self):
        self.rows = [
            packet(b'oak', (5, -1, 0), b''),
            packet(b'oak', (-1, 1, 0), bytes(range(56))),
            packet(b'wall', (0, 0, 3), bytes(56 * 100)),
            packet(b'wall', (0, 0, 3), bytes(56 * 99)),
        ]

    def test_exact_random_access_versions_and_determinism(self):
        data = encode(self.rows)
        self.assertEqual(data, encode(reversed(self.rows)))
        pack = ModelPack(data)
        for index in (2, 1, 3, 0, 2):
            row = self.rows[index]
            self.assertEqual(pack.read(row[-32:]), row)
        with self.assertRaises(KeyError):
            pack.read(bytes(32))
        self.assertLess(len(data), sum(map(len, self.rows)))

    def test_envelopes_bounds_and_duplicates(self):
        for rows in ([], self.rows * 2, [b''], [self.rows[1][:-1]], [self.rows[2] + b'x']):
            with self.assertRaises(ValueError):
                encode(rows)
        broken = bytearray(self.rows[1])
        broken[47] ^= 1
        broken[-32:] = checksum(broken[:-32])
        with self.assertRaises(ValueError):
            encode([bytes(broken)])
        data = encode(self.rows)
        for candidate in (data[:-1], data + b'x', b'z' + data[1:], data[:30], data[:12] + bytes(4) + data[16:]):
            with self.assertRaises(ValueError):
                ModelPack(candidate)
        index = ROOT.size + 1 + len(b'oak') + 1 + len(b'wall')
        end = index + len(self.rows) * ROW.size
        for offset in (index, index + ROW.size - 4, end):
            damaged = bytearray(data)
            damaged[offset] ^= 1
            with self.assertRaises(ValueError):
                ModelPack(bytes(damaged))
        # A self-consistent index still cannot address outside its payload.
        damaged = bytearray(data)
        struct.pack_into('<I', damaged, index + ROW.size - 4, 0xffffffff)
        damaged[end:end+32] = checksum(damaged[:end])
        with self.assertRaises(ValueError):
            ModelPack(bytes(damaged))

    def test_corrupt_payload_isolated(self):
        for row in self.rows[1:]:
            data = bytearray(encode(self.rows))
            pack = ModelPack(bytes(data))
            stop = pack.rows[row[-32:]][-1]
            data[len(data) - len(pack.payload) + stop - 1] ^= 1
            changed = ModelPack(bytes(data))
            with self.assertRaises(ValueError):
                changed.read(row[-32:])
            self.assertEqual(changed.read(self.rows[0][-32:]), self.rows[0])

    def test_inspector_writes_nothing_and_checks_path_identity(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            world = root / 'sample.trw'
            world.write_bytes(world_inspector.encode({'terrain': b'opaque'}))
            blobs = root / 'sample.trw.models' / checksum(b'oak').hex() / 'blobs'
            blobs.mkdir(parents=True)
            row = self.rows[1]
            name = blobs / (row[-32:].hex() + '.tfrg')
            name.write_bytes(row)
            before = {p: p.read_bytes() for p in root.rglob('*') if p.is_file()}
            with redirect_stdout(StringIO()) as output:
                self.assertEqual(world_inspector.main(['model-pack-check', str(world)]), 0)
            self.assertEqual(json.loads(output.getvalue())['verified_blobs'], 1)
            self.assertEqual(before, {p: p.read_bytes() for p in root.rglob('*') if p.is_file()})
            name.write_bytes(self.rows[0])
            with redirect_stdout(StringIO()):
                self.assertEqual(world_inspector.main(['model-pack-check', str(world)]), 1)
