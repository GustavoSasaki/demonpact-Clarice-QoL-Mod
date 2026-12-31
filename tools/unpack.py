import os, sys, struct, zlib, re

src, out = sys.argv[1], os.path.realpath(sys.argv[2])
os.mkdir(out)  # fails if it already exists, so nothing is overwritten
d = open(src, 'rb').read()
assert d[:8] == b'RGSSAD\x00\x03', d[:8]
M = 0xFFFFFFFF
key = (struct.unpack_from('<I', d, 8)[0] * 9 + 3) & M
kb = struct.pack('<I', key)
pos, count = 12, 0
while True:
    off = struct.unpack_from('<I', d, pos)[0] ^ key
    if off == 0:
        break
    size, fkey, nlen = (v ^ key for v in struct.unpack_from('<III', d, pos + 4))
    pos += 16
    name = bytes(b ^ kb[i % 4] for i, b in enumerate(d[pos:pos+nlen])).decode('utf-8')
    pos += nlen
    path = os.path.realpath(os.path.join(out, name.replace('\\', '/')))
    assert path.startswith(out + os.sep), name
    ks, k = bytearray(), fkey
    for _ in range((size + 3) // 4):
        ks += struct.pack('<I', k)
        k = (k * 7 + 3) & M
    data = (int.from_bytes(d[off:off+size], 'little') ^ int.from_bytes(ks[:size], 'little')).to_bytes(size, 'little')
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, 'wb').write(data)
    count += 1
print('extracted', count, 'files')

# Scripts.rvdata2: Marshal array of [id, name, zlib(code)]
class R:
    def __init__(s, b): s.b, s.p, s.syms, s.objs = b, 2, [], []
    def byte(s):
        s.p += 1; return s.b[s.p-1]
    def num(s):
        c = s.byte(); c -= 256 if c > 127 else 0
        if c == 0: return 0
        if c > 4: return c - 5
        if c < -4: return c + 5
        n = abs(c); v = int.from_bytes(s.b[s.p:s.p+n], 'little'); s.p += n
        return v if c > 0 else v - (1 << (8*n))
    def raw(s):
        n = s.num(); s.p += n; return s.b[s.p-n:s.p]
    def obj(s):
        t = chr(s.byte())
        if t == 'i': return s.num()
        if t == '"':
            v = s.raw(); s.objs.append(v); return v
        if t == '[':
            a = []; s.objs.append(a)
            for _ in range(s.num()): a.append(s.obj())
            return a
        if t == 'I':
            v = s.obj()
            for _ in range(s.num()): s.obj(); s.obj()
            return v
        if t == ':':
            v = s.raw(); s.syms.append(v); return v
        if t == ';': return s.syms[s.num()]
        if t == '@': return s.objs[s.num()]
        if t in 'TF0': return {'T': True, 'F': False, '0': None}[t]
        raise ValueError(t)

sdir = os.path.join(out, 'Scripts')
os.mkdir(sdir)
scripts = R(open(os.path.join(out, 'Data', 'Scripts.rvdata2'), 'rb').read()).obj()
n = 0
for i, (_, name, blob) in enumerate(scripts):
    code = zlib.decompress(blob)
    label = re.sub(r'[^\w\- ]+', '_', name.decode('utf-8', 'replace')).strip()[:60] or 'untitled'
    if code.strip():
        open(os.path.join(sdir, f'{i:03d} {label}.rb'), 'wb').write(code); n += 1
print('scripts written', n)
