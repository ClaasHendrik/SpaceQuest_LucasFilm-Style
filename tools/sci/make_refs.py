"""Writes the reference screens the art pipeline reads (tools/paint/ref/sNNN.png, 320x200 with the 190-row picture below a 10-row
bar) from the decoded SCI pictures. Usage: python3 make_refs.py <dir with v###.npy> <ref dir>"""
import sys
import numpy as np
from PIL import Image
sys.path.insert(0, __file__.rsplit("/", 1)[0])
from sci_pic import EGA

# screen number used by tools/paint/build_act1.py  ->  SCI picture number
MAP = {14: 2, 15: 3, 16: 4, 18: 10, 19: 12, 20: 13, 21: 11, 22: 8, 23: 15, 25: 5, 26: 6, 27: 7, 28: 8, 29: 14}

if __name__ == "__main__":
    src, dst = sys.argv[1], sys.argv[2]
    pal = np.array(EGA, np.uint8)
    for s, p in MAP.items():
        v = np.load("%s/v%03d.npy" % (src, p))
        img = np.zeros((200, 320, 3), np.uint8)
        img[10:200] = pal[v]
        Image.fromarray(img).save("%s/s%03d.png" % (dst, s))
    print(len(MAP), "reference screens written")
