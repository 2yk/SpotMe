"""Band row: the seated cable row's movement with a band from a post at chest height."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import slab, line, write, base

ns, b = base("seated-cable-row")
ANCHOR = [174, ns["ANCHOR"][1], 0]
props = [slab([[36, ns["SEAT_Y"]], [86, ns["SEAT_Y"]]], -13, 13, 7), line([[60, 163, 0], [60, 181, 0]], 6),
         line([[44, 163, 0], [44, 181, 0]], 6), line([[ANCHOR[0], 181, 0], [ANCHOR[0], 64, 0]], 7),
         slab([[ANCHOR[0] - 8, 181], [ANCHOR[0] + 6, 181]], -10, 10, 4)]
load = [{"type": "band", "handle": "grip", "at": "handL", "anchor": ANCHOR},
        {"type": "band", "handle": "grip", "at": "handR", "anchor": ANCHOR}]
write("band-row", b["start"], b["end"], props, load, tempo=2.8)
