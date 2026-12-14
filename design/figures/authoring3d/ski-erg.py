"""Ski erg: facing the tall machine, both handles pulled from overhead down past the hips as the body folds."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write, base

ANKLE = [74, 176, 12]
MAST = 156


def pose(down):
    pelvis = [58, 122, 0] if down else [80, 104, 0]
    p = trunk(pelvis, -40 if down else -86, head_ang=-30 if down else -84)
    p["ankleL"] = list(ANKLE)
    p["toeL"] = [ANKLE[0] + 12.5, 179, 13]
    p["kneeL"] = joint(p["hipL"], p["ankleL"], L["thigh"], L["shin"], [1, -0.3, 0.2])
    sh = p["shoulderL"]
    hand = [sh[0] - 19, sh[1] + 46, 17] if down else [sh[0] + 34, sh[1] - 35, 17]
    p["elbowL"] = joint(sh, hand, L["upper"], L["fore"], [-0.4, 0.2, 1])
    p["handL"] = hand
    return mirror(p)


start, end = pose(False), pose(True)
for k in ("ankleL", "ankleR", "toeL", "toeR"):
    end[k] = start[k]
TOP = [MAST - 12, 16]
props = [line([[MAST, 181, 0], [MAST, 16, 0]], 8), line([[MAST, 18, 12], [MAST, 18, -12]], 6),
         slab([[MAST - 34, 181], [MAST + 14, 181]], -16, 16, 4)]
load = [{"type": "cable", "handle": "grip", "at": "handL", "anchor": [TOP[0], TOP[1], 12]},
        {"type": "cable", "handle": "grip", "at": "handR", "anchor": [TOP[0], TOP[1], -12]}]
write("ski-erg", start, end, props, load, tempo=1.6, yaw=26)
