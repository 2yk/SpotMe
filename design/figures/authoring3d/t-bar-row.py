"""T-bar row: straddling a lever that pivots on the floor behind, hinged at the hips, the loaded end rowed to the chest."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write, base

ns, b = base("barbell-row")
PIVOT = [16, 176, 0]


def pose(up):
    p = ns["pose"](up)
    for s, k in (("L", 1), ("R", -1)):
        hand = [p["hand" + s][0], p["hand" + s][1], 9 * k]
        p["hand" + s] = hand
        p["elbow" + s] = joint(p["shoulder" + s], hand, L["upper"], L["fore"], [-1, -0.6 if up else 0, 0.5 * k])
    return p


start, end = pose(False), pose(True)
props = [slab([[PIVOT[0] - 9, 181], [PIVOT[0] + 9, 181]], -10, 10, 5), line([[PIVOT[0], 181, 0], PIVOT], 6)]
load = [{"type": "pad", "at": ["handL", "handR"], "length": 24, "w": 5, "pivot": PIVOT},
        {"type": "held", "kind": "plate", "at": "hands", "offset": [9, 4, 0], "axis": [1, -0.3, 0]}]
write("t-bar-row", start, end, props, load, tempo=2.6, yaw=-30)
