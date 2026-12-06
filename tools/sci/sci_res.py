"""Reader for Sierra SCI0 resource files (RESOURCE.MAP + RESOURCE.00x), as used by Space Quest III.
Usage: python3 sci_res.py <game_dir> <out_dir>   -> writes <out_dir>/<type>.<number> raw (decompressed) files.
Resource types: 0 view, 1 pic, 2 script, 3 text, 4 sound, 5 memory, 6 vocab, 7 font, 8 cursor, 9 patch."""
import os
import struct
import sys

TYPES = ["view", "pic", "script", "text", "sound", "memory", "vocab", "font", "cursor", "patch"]


class Bits:
    def __init__(self, data, msb):
        self.d, self.pos, self.msb = data, 0, msb

    def get(self, n):
        v = 0
        for i in range(n):
            byte = self.d[self.pos >> 3] if (self.pos >> 3) < len(self.d) else 0
            if self.msb:
                bit = (byte >> (7 - (self.pos & 7))) & 1
                v = (v << 1) | bit
            else:
                bit = (byte >> (self.pos & 7)) & 1
                v |= bit << i
            self.pos += 1
        return v


def lzw(data, size, early=0):
    """SCI0 LZW: LSB-first codes of 9..12 bits, 256 = reset, 257 = end."""
    b = Bits(data, False)
    out = bytearray()
    table = [bytes([i]) for i in range(256)] + [b"", b""]
    nbits, prev = 9, None
    while len(out) < size:
        t = b.get(nbits)
        if t == 0x101:
            break
        if t == 0x100:
            table = table[:258]
            nbits, prev = 9, None
            continue
        if t < len(table):
            s = table[t]
        elif t == len(table) and prev is not None:
            s = prev + prev[:1]
        else:
            raise ValueError("bad code %d" % t)
        out += s
        if prev is not None:
            table.append(prev + s[:1])
        prev = s
        if len(table) >= (1 << nbits) - early and nbits < 12:
            nbits += 1
    return bytes(out[:size])


def huffman(data, size):
    nn, term = data[0], data[1] | 0x100
    nodes = data[2:2 + nn * 2]
    b = Bits(data[2 + nn * 2:], True)
    out = bytearray()
    while len(out) < size:
        i = 0
        while nodes[i * 2 + 1]:
            if b.get(1):
                nx = nodes[i * 2 + 1] & 0x0F
                if nx == 0:
                    c = b.get(8) | 0x100
                    break
            else:
                nx = nodes[i * 2 + 1] >> 4
            i += nx
        else:
            c = nodes[i * 2]
        if c == term:
            break
        out.append(c & 0xFF)
    return bytes(out)


def load(game):
    m = open(os.path.join(game, "RESOURCE.MAP"), "rb").read()
    vols = {}
    res = {}
    for i in range(0, len(m) - 6, 6):
        a, o = struct.unpack("<HI", m[i:i + 6])
        t, n, v, off = a >> 11, a & 0x7FF, o >> 26, o & 0x3FFFFFF
        if v not in vols:
            vols[v] = open(os.path.join(game, "RESOURCE.%03d" % v), "rb").read()
        d = vols[v]
        rid, pk, un, meth = struct.unpack("<HHHH", d[off:off + 8])
        body = d[off + 8:off + 4 + pk]
        if meth == 0:
            raw = body
        elif meth == 1:
            raw = lzw(body, un)
        elif meth == 2:
            raw = huffman(body, un)
        else:
            raw = None
        res[(t, n)] = (raw, un, meth)
    return res


if __name__ == "__main__":
    res = load(sys.argv[1])
    os.makedirs(sys.argv[2], exist_ok=True)
    bad = 0
    for (t, n), (raw, un, meth) in sorted(res.items()):
        if raw is None or len(raw) != un:
            bad += 1
        if raw is not None:
            open(os.path.join(sys.argv[2], "%s.%03d" % (TYPES[t], n)), "wb").write(raw)
    print(len(res), "resources,", bad, "with wrong size")
