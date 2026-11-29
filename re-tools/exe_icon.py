"""Save the main icon of a Windows executable as an .ico file (for linking the rebuilt program with the same icon).

usage: python -I exe_icon.py <program.exe> <out.ico>
"""
import struct, sys


def resources(b):
    """{(type id, name id, language): data} of the numbered resources of a PE file"""
    pe = struct.unpack_from('<I', b, 0x3c)[0]
    if b[pe:pe + 4] != b'PE\0\0':
        raise SystemExit('not a PE file')
    nsec, opt_size = struct.unpack_from('<H', b, pe + 6)[0], struct.unpack_from('<H', b, pe + 20)[0]
    opt = pe + 24
    dirs = opt + (96 if struct.unpack_from('<H', b, opt)[0] == 0x10b else 112)
    rsrc_rva = struct.unpack_from('<I', b, dirs + 2 * 8)[0]
    sections = [struct.unpack_from('<IIII', b, opt + opt_size + 40 * i + 8) for i in range(nsec)]

    def offset(rva):
        for vsize, va, size, raw in sections:
            if va <= rva < va + max(vsize, size):
                return rva - va + raw
        raise SystemExit('resource address outside every section')

    base = offset(rsrc_rva)
    out = {}

    def walk(at, path):
        named, numbered = struct.unpack_from('<HH', b, at + 12)
        for i in range(named + numbered):
            key, ptr = struct.unpack_from('<II', b, at + 16 + 8 * i)
            if ptr & 0x80000000:
                walk(base + (ptr & 0x7fffffff), path + (key,))
            else:
                rva, size = struct.unpack_from('<II', b, base + ptr)
                out[path + (key,)] = b[offset(rva):offset(rva) + size]

    walk(base, ())
    return out


def main(exe, out):
    res = resources(open(exe, 'rb').read())
    groups = sorted((k for k in res if k[0] == 14), key=lambda k: (k[1] & 0x80000000 != 0, k[1]))      # RT_GROUP_ICON
    if not groups:
        raise SystemExit('the program has no icon')
    group = res[groups[0]]
    count = struct.unpack_from('<H', group, 4)[0]
    images = []
    for i in range(count):
        entry = group[6 + 14 * i:6 + 14 * i + 14]
        ident = struct.unpack_from('<H', entry, 12)[0]
        data = next(v for k, v in res.items() if k[0] == 3 and k[1] == ident)                          # RT_ICON
        images.append((entry[:8], data))
    at = 6 + 16 * count
    head, body = struct.pack('<HHH', 0, 1, count), b''
    for meta, data in images:
        head += meta + struct.pack('<II', len(data), at)
        at += len(data)
        body += data
    open(out, 'wb').write(head + body)
    print('icon with', count, 'images written to', out)


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
