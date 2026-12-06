"""Exports, for every Act 1 room, a walk mask and a depth map from the picture's control and priority layers.
  assets/backgrounds/<room>_walk.png  320x160, white = walkable (control colour is not 15 = blocked)
  assets/backgrounds/<room>_pri.png   320x160, grey level = priority * 16 (0 = none)
Usage: python3 make_walk.py <dir with p###.npy/c###.npy> <backgrounds dir>"""
import sys
import json
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOMS = {"crash_site": 2, "junk_field": 3, "junk_tower": 4, "tube_entrance": 5, "wire_tube": 6, "robot_head": 7, "yard": 8,
         "yard_ladder": 8, "conveyor": 10, "rail_tower": 11, "rail_west": 12, "rail_window": 13, "dark_room": 15, "cockpit": 14}

ROOMDATA = {r["id"]: r for r in json.load(open(__file__.rsplit("/tools/", 1)[0] + "/data/act1_rooms.json"))}

if __name__ == "__main__":
    src, dst = sys.argv[1], sys.argv[2]
    ys = np.minimum(((np.arange(160) + 0.5) * 190 / 160).astype(int), 189)
    for room, n in ROOMS.items():
        c = np.load("%s/c%03d.npy" % (src, n))[ys]
        p = np.load("%s/p%03d.npy" % (src, n))[ys]
        m = Image.fromarray(np.where(c == 15, 0, 255).astype(np.uint8))
        m = m.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(5))       # closing: thin control lines must not split the floor
        a = np.asarray(m) > 0
        poly = Image.new("L", (320, 160), 0)
        ImageDraw.Draw(poly).polygon([tuple(q) for q in ROOMDATA[room]["walk"]], fill=255)
        pa = np.asarray(poly.filter(ImageFilter.MaxFilter(13))) > 0                    # the old hand-made polygon, 6 px wider
        if room == "robot_head":
            a[:105] = False                                                            # the polygon is wrong here: only the floor band
        elif room != "dark_room":
            a &= pa
        Image.fromarray((a * 255).astype(np.uint8)).save("%s/%s_walk.png" % (dst, room))
        Image.fromarray((p * 16).astype(np.uint8)).save("%s/%s_pri.png" % (dst, room))
    print(len(ROOMS), "rooms")
