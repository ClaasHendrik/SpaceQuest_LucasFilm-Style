"""Renderer for SCI0 EGA picture resources (as used by Space Quest III).
render(data) -> (visual, priority, control), three 190x320 uint8 arrays (visual = EGA colour 0..15).
Brush textures are approximated with deterministic noise (the original table is not reproduced)."""
import numpy as np
from collections import deque

EGA = [(0, 0, 0), (0, 0, 170), (0, 170, 0), (0, 170, 170), (170, 0, 0), (170, 0, 170), (170, 85, 0), (170, 170, 170),
       (85, 85, 85), (85, 85, 255), (85, 255, 85), (85, 255, 255), (255, 85, 85), (255, 85, 255), (255, 255, 85), (255, 255, 255)]
W, H = 320, 190


def _default_palette():
    """The standard Sierra SCI0 EGA table (nibbles = the two dither colours); the other three palettes are solid colours."""
    p0 = [0x00, 0x11, 0x22, 0x33, 0x44, 0x55, 0x66, 0x77, 0x88, 0x99, 0xAA, 0xBB, 0xCC, 0xDD, 0xEE, 0x88,
          0x88, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x88, 0x88, 0xF9, 0xFA, 0xFB, 0xFC, 0xFD, 0xFE, 0xFF,
          0x08, 0x19, 0x2A, 0x3B, 0x4C, 0x5D, 0x6E, 0x88]
    solid = [(c % 16) * 17 for c in range(40)]
    solid[15] = 0xFF
    return [list(p0), list(solid), list(solid), list(solid)]


class Pic:
    def __init__(self):
        self.vis = np.full((H, W), 15, np.uint8)
        self.pri = np.zeros((H, W), np.uint8)
        self.ctl = np.zeros((H, W), np.uint8)
        self.pal = _default_palette()
        self.color = 0
        self.prio = 0
        self.cval = 0
        self.en_vis = self.en_pri = self.en_ctl = False
        self.pflags = 0
        self.psize = 0
        self.used_pal_idx = set()
        self.rng = 1
        self.bands = None

    # --- pixel plotting
    def plot(self, x, y):
        if not (0 <= x < W and 0 <= y < H):
            return
        if self.en_vis:
            c = self.color
            self.vis[y, x] = (c >> 4) if (x ^ y) & 1 else (c & 15)
        if self.en_pri:
            self.pri[y, x] = self.prio
        if self.en_ctl:
            self.ctl[y, x] = self.cval

    def line(self, x0, y0, x1, y1):
        dx, dy = abs(x1 - x0), abs(y1 - y0)
        sx, sy = (1 if x1 > x0 else -1), (1 if y1 > y0 else -1)
        err = dx - dy
        while True:
            self.plot(x0, y0)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 > -dy:
                err -= dy
                x0 += sx
            if e2 < dx:
                err += dx
                y0 += sy

    def brush(self, x, y, code):
        s = self.psize
        if s == 0:
            self.plot(x, y)
            return
        x = min(max(x, s), W - 1 - s)
        y = min(max(y, s), H - 1 - s)
        rect = bool(self.pflags & 0x10)
        tex = bool(self.pflags & 0x20)
        for yy in range(y - s, y + s + 1):
            for xx in range(x - s, x + s + 1):
                if not rect and (xx - x) ** 2 + (yy - y) ** 2 > s * s + s:
                    continue
                if tex:
                    self.rng = (self.rng * 1103515245 + 12345 + code) & 0x7FFFFFFF
                    if (self.rng >> 16) & 3:
                        continue
                self.plot(xx, yy)

    def fill(self, x, y):
        if not (0 <= x < W and 0 <= y < H):
            return
        if self.en_vis:
            arr, empty = self.vis, 15
        elif self.en_pri:
            arr, empty = self.pri, 0
        elif self.en_ctl:
            arr, empty = self.ctl, 0
        else:
            return
        if arr[y, x] != empty:
            return
        q = deque([(x, y)])
        seen = np.zeros((H, W), bool)
        seen[y, x] = True
        while q:
            cx, cy = q.popleft()
            self.plot(cx, cy)
            for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                if 0 <= nx < W and 0 <= ny < H and not seen[ny, nx] and arr[ny, nx] == empty:
                    seen[ny, nx] = True
                    q.append((nx, ny))
        # a dithered fill leaves 'empty' pixels where the colour equals it; harmless for our colours


def _abs(d, i):
    b0, b1, b2 = d[i], d[i + 1], d[i + 2]
    return b1 | ((b0 & 0xF0) << 4), b2 | ((b0 & 0x0F) << 8), i + 3


def render(d):
    p = Pic()
    i, n = 0, len(d)
    while i < n:
        op = d[i]
        i += 1
        if op == 0xFF:
            break
        if op == 0xF0:
            v = d[i]; i += 1
            p.used_pal_idx.add(v)
            p.color = p.pal[(v // 40) % 4][v % 40]
            p.en_vis = True
        elif op == 0xF1:
            p.en_vis = False
        elif op == 0xF2:
            p.prio = d[i] & 15; i += 1
            p.en_pri = True
        elif op == 0xF3:
            p.en_pri = False
        elif op == 0xFB:
            p.cval = d[i] & 15; i += 1
            p.en_ctl = True
        elif op == 0xFC:
            p.en_ctl = False
        elif op == 0xF9:
            p.pflags = d[i]; p.psize = d[i] & 7; i += 1
        elif op in (0xF5, 0xF6, 0xF7):
            x, y, i = _abs(d, i)
            p.plot(x, y)
            while i < n and d[i] < 0xF0:
                if op == 0xF6:
                    nx, ny, i = _abs(d, i)
                elif op == 0xF5:
                    dy = d[i]; dx = d[i + 1]; i += 2
                    ny = y - (dy & 0x7F) if dy & 0x80 else y + dy
                    nx = x + (dx - 256 if dx & 0x80 else dx)
                else:
                    b = d[i]; i += 1
                    nx = x - ((b >> 4) & 7) if b & 0x80 else x + (b >> 4)
                    ny = y - (b & 7) if b & 0x08 else y + (b & 7)
                p.line(x, y, nx, ny)
                x, y = nx, ny
        elif op == 0xF8:
            while i < n and d[i] < 0xF0:
                x, y, i = _abs(d, i)
                p.fill(x, y)
        elif op in (0xF4, 0xFA, 0xFD):
            code = 0
            if p.pflags & 0x20:
                code = (d[i] >> 1) & 0x7F; i += 1
            x, y, i = _abs(d, i)
            p.brush(x, y, code)
            while i < n and d[i] < 0xF0:
                if p.pflags & 0x20:
                    code = (d[i] >> 1) & 0x7F; i += 1
                if op == 0xFA:
                    x, y, i = _abs(d, i)
                elif op == 0xFD:
                    dy = d[i]; dx = d[i + 1]; i += 2
                    y = y - (dy & 0x7F) if dy & 0x80 else y + dy
                    x = x + (dx - 256 if dx & 0x80 else dx)
                else:
                    b = d[i]; i += 1
                    x = x - ((b >> 4) & 7) if b & 0x80 else x + (b >> 4)
                    y = y - (b & 7) if b & 0x08 else y + (b & 7)
                p.brush(x, y, code)
        elif op == 0xFE:
            sub = d[i]; i += 1
            if sub == 0:
                while i < n and d[i] < 0xF0:
                    a, b = d[i], d[i + 1]; i += 2
                    p.pal[(a // 40) % 4][a % 40] = b
            elif sub == 1:
                k = d[i]; i += 1
                p.pal[k % 4] = list(d[i:i + 40]); i += 40
            elif sub == 2:
                i += 41
            elif sub in (3, 5):
                i += 1
            elif sub in (4, 6):
                pass
            elif sub == 7:
                break                                        # embedded view: not handled
            elif sub == 8:
                p.bands = list(d[i:i + 14]); i += 14
        else:
            pass                                             # stray data byte
    return p.vis, p.pri, p.ctl, p
