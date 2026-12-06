"""SCI0 view (sprite) decoder. decode(data) -> list of loops, each a list of (RGBA image, xdisp, ydisp)."""
import struct
import numpy as np
from PIL import Image
from sci_pic import EGA


def u16(d, o):
    return d[o] | (d[o + 1] << 8)


def decode_cell(d, o):
    w, h = u16(d, o), u16(d, o + 2)
    xd, yd = struct.unpack("bb", d[o + 4:o + 6])
    clear = d[o + 6]
    if not (0 < w <= 320 and 0 < h <= 200):
        return None
    img = np.full((h, w), clear, np.uint8)
    p = o + 7
    for y in range(h):
        x = 0
        while x < w:
            b = d[p]
            p += 1
            c, run = b & 15, b >> 4
            img[y, x:x + run] = c
            x += run
        if x != w:
            raise ValueError('row overrun')
    rgba = np.zeros((h, w, 4), np.uint8)
    pal = np.array(EGA, np.uint8)
    rgba[..., :3] = pal[img]
    rgba[..., 3] = np.where(img == clear, 0, 255)
    return Image.fromarray(rgba, "RGBA"), xd, yd


def decode(d):
    loops_n = u16(d, 0)
    out = []
    for i in range(loops_n):
        lo = u16(d, 8 + i * 2)
        n = u16(d, lo)
        cells = []
        for k in range(n):
            co = u16(d, lo + 4 + k * 2)
            c = decode_cell(d, co)
            if c is None:
                raise ValueError("bad cell")
            cells.append(c)
        out.append(cells)
    return out
