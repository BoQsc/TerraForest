# SPDX-License-Identifier: 0BSD
"""Read-only x64 PE function bounds and candidate RIP-relative string references.

This is supporting binary evidence, not a disassembler or recovered symbol table.
Instruction-pattern matches may include inline helpers or false positives.
"""
import argparse
import hashlib
import json
import struct
from pathlib import Path


def inspect(path, addresses):
    data = path.read_bytes()
    pe = struct.unpack_from('<I', data, 60)[0]
    if data[pe:pe+4] != b'PE\0\0' or struct.unpack_from('<H', data, pe+4)[0] != 0x8664:
        raise ValueError('Expected x64 PE image')
    count = struct.unpack_from('<H', data, pe+6)[0]
    optional_size = struct.unpack_from('<H', data, pe+20)[0]
    sections = []
    for index in range(count):
        at = pe+24+optional_size+40*index
        size, rva, disk_size, disk_offset = struct.unpack_from('<IIII', data, at+8)
        sections.append((data[at:at+8].rstrip(b'\0'), rva, size, disk_offset, disk_size))
    def offset(rva):
        for _, start, size, disk, disk_size in sections:
            if start <= rva < start+min(size,disk_size):
                return disk+rva-start
        return None
    table = next(section for section in sections if section[0] == b'.pdata')
    functions = [struct.unpack_from('<III', data, table[3]+index)
                 for index in range(0,min(table[2],table[4])-11,12)]
    result = []
    for address in addresses:
        matches = [(begin,end) for begin,end,_ in functions if begin <= address < end]
        for begin,end in matches:
            at = offset(begin)
            if at is None or end-begin > 1024*1024:
                raise ValueError('Unbounded or unmapped function')
            body = data[at:at+end-begin]
            references = []
            for index in range(len(body)-7):
                if body[index] not in range(0x40,0x50) or body[index+1] != 0x8d or body[index+2]&0xc7 != 5:
                    continue
                reference = begin+index+7+struct.unpack_from('<i',body,index+3)[0]
                position = offset(reference)
                if position is None:
                    continue
                string = data[position:position+220].split(b'\0')[0]
                if 5 < len(string) < 220 and all(32 <= byte < 127 for byte in string):
                    item = dict(rva=hex(reference), text=string.decode('ascii'))
                    if item not in references:
                        references.append(item)
            result.append(dict(rva=hex(address), begin=hex(begin), end=hex(end), candidate_references=references))
    return dict(image=str(path), sha256=hashlib.sha256(data).hexdigest(), bytes=len(data), functions=result)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('image',type=Path)
    parser.add_argument('rva',nargs='+',type=lambda value:int(value,0))
    args = parser.parse_args()
    print(json.dumps(inspect(args.image,args.rva),indent=2))
