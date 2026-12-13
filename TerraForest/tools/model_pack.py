# SPDX-License-Identifier: 0BSD
"""Read-only format experiment for the world inspector. No save publication."""
from hashlib import sha256
from pathlib import Path
import re
import struct
import zlib

from retained_artifacts import ordinary, ordinary_ancestors

ROOT = struct.Struct('<8sII')
ROW = struct.Struct('<32s12sHII')  # TFMR digest, exact xyz bytes, asset, instances, end offset
MAGIC = b'TFMP\x01\0\0\0'
REGION = b'TFMR\x01\0\0\0'
INSTANCES = b'TFSI\x01\0\0\0'
MAX_RECORDS = 65536
MAX_BYTES = 32 * 1024**2
MAX_PACKET = 104 + 128 + 56 * 100000


def checksum(data):
    return sha256(data).digest()


def split(packet):
    if (not 105 <= len(packet) <= MAX_PACKET or packet[:8] != REGION
            or packet[24:32] != INSTANCES):
        raise ValueError('Unexpected model packet')
    size, = struct.unpack_from('<I', packet, 20)
    length, count = struct.unpack_from('<II', packet, 32)
    if (size != len(packet) - 56 or not 1 <= length <= 128 or count > 100000
            or size != 48 + length + count * 56
            or checksum(packet[24:-64]) != packet[-64:-32] or checksum(packet[:-32]) != packet[-32:]):
        raise ValueError('Corrupt model packet')
    return packet[40:40 + length], packet[8:20], packet[40 + length:-64]


def encode(packets):
    """Factor repeated names and envelopes. Never decode or round a transform."""
    records = {}
    total = 0
    for packet in packets:
        total += len(packet)
        if total > MAX_BYTES or len(records) >= MAX_RECORDS:
            raise ValueError('Model pack input budget exceeded')
        asset, coords, raw = split(packet)
        key = packet[-32:]
        if key in records:
            raise ValueError('Duplicate model digest')
        records[key] = asset, coords, raw
    assets = sorted({row[0] for row in records.values()})
    if not records or len(assets) > 256:
        raise ValueError('Expected a bounded nonempty set of model collections')
    identifiers = {asset: i for i, asset in enumerate(assets)}
    index = bytearray(ROOT.pack(MAGIC, len(assets), len(records)))
    for asset in assets:
        index.append(len(asset))
        index.extend(asset)
    payload = bytearray()
    for key, (asset, coords, raw) in sorted(records.items()):
        compressed = zlib.compress(raw, 1)
        payload.extend(compressed if len(compressed) < len(raw) else raw)
        index.extend(ROW.pack(key, coords, identifiers[asset], len(raw) // 56, len(payload)))
    return bytes(index) + checksum(index) + bytes(payload)


class ModelPack:
    """Index verification is independent of lazy per-packet validation."""
    def __init__(self, data):
        if not isinstance(data, bytes) or not ROOT.size <= len(data) <= MAX_BYTES:
            raise ValueError('Invalid model pack size')
        magic, groups, count = ROOT.unpack_from(data)
        if magic != MAGIC or not 1 <= groups <= 256 or not groups <= count <= MAX_RECORDS:
            raise ValueError('Invalid model pack header')
        pos = ROOT.size
        assets = []
        for _ in range(groups):
            if pos >= len(data) or not 1 <= data[pos] <= 128:
                raise ValueError('Invalid asset length')
            length = data[pos]
            asset = data[pos + 1:pos + 1 + length]
            if len(asset) != length or (assets and asset <= assets[-1]):
                raise ValueError('Invalid asset ordering')
            pos += 1 + length
            assets.append(asset)
        end = pos + count * ROW.size
        if end + 32 > len(data) or checksum(data[:end]) != data[end:end + 32]:
            raise ValueError('Corrupt model pack index')
        self.payload = memoryview(data)[end + 32:]
        self.rows = {}
        previous = b''
        start = total = 0
        for key, coords, group, instances, stop in ROW.iter_unpack(memoryview(data)[pos:end]):
            if (previous >= key or group >= groups or instances > 100000 or stop > len(self.payload)
                    or not 0 <= stop - start <= 56 * instances or (instances and start == stop)):
                raise ValueError('Invalid model pack entry')
            total += 104 + len(assets[group]) + instances * 56
            if total > MAX_BYTES:
                raise ValueError('Model pack expansion budget exceeded')
            self.rows[key] = assets[group], coords, instances, start, stop
            previous, start = key, stop
        if start != len(self.payload):
            raise ValueError('Trailing model pack data')

    def read(self, key):
        asset, coords, count, start, stop = self.rows[key]
        size = count * 56
        raw = self.payload[start:stop]
        if len(raw) != size:
            decoder = zlib.decompressobj()
            try:
                raw = decoder.decompress(raw, size + 1)
            except zlib.error as error:
                raise ValueError('Invalid compressed model data') from error
            if not decoder.eof or decoder.unused_data or len(raw) != size:
                raise ValueError('Model expansion length mismatch')
        body = INSTANCES + struct.pack('<II', len(asset), count) + asset + raw
        packet = REGION + coords + struct.pack('<I', len(body) + 32) + body + checksum(body)
        if checksum(packet) != key:
            raise ValueError('Model digest mismatch')
        return packet + key


def inspect(world):
    """Include all local TFMR blobs, including inactive versions. Touch no catalog or lock."""
    folder = Path(str(world) + '.models')
    ordinary_ancestors(folder)
    ordinary(folder)
    packets = {}
    total = 0
    for collection in folder.iterdir():
        ordinary(collection)
        if not re.fullmatch('[0-9a-f]{64}', collection.name) or not collection.is_dir():
            continue
        blobs = collection / 'blobs'
        if not blobs.exists():
            continue
        ordinary(blobs)
        for path in blobs.glob('*.tfrg'):
            info = ordinary(path)
            total += info.st_size
            if info.st_size > MAX_PACKET or total > MAX_BYTES or len(packets) >= MAX_RECORDS:
                raise ValueError('Model pack inspection budget exceeded')
            with path.open('rb') as stream:
                packet = stream.read(info.st_size + 1)
            asset, _, _ = split(packet)
            key = packet[-32:]
            if (len(packet) != info.st_size or checksum(asset).hex() != collection.name
                    or key.hex() != path.stem or key in packets):
                raise ValueError('Unexpected model blob identity')
            packets[key] = packet
    data = encode(packets.values())
    pack = ModelPack(data)
    for key, original in packets.items():
        if pack.read(key) != original:
            raise ValueError('Packed model differs from its source')
    return dict(scope='Read-only in-memory TFMR experiment, including inactive versions',
                verified_blobs=len(packets), source_bytes=total, pack_bytes=len(data),
                pack_sha256=checksum(data).hex(), bytes_saved=total - len(data))
