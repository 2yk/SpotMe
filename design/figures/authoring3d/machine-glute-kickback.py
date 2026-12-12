"""Glute kickback machine: leaning the chest on a pad, standing on one leg; the other foot pushes a plate back
until the leg is straight behind."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, line, slab, write

PELVIS = [96, 106, 0]
TORSO = -28


def pose(thigh, shin):
    p = trunk(PELVIS, TORSO, head_ang=-20)
    p["ankleR"] = [102, 176, -9]
    p["toeR"] = [114.4, 179, -9]
    p["kneeR"] = joint(p["hipR"], p["ankleR"], L["thigh"], L["shin"], [1, 0, 0])
    p["kneeL"] = P(p["hipL"], thigh, L["thigh"])
    p["ankleL"] = P(p["kneeL"], shin, L["shin"])
    p["toeL"] = P(p["ankleL"], shin - 80, L["foot"])
    for s, k in (("L", 1), ("R", -1)):
        hand = [158, 108, 16 * k]
        p["elbow" + s] = joint(p["shoulder" + s], hand, L["upper"], L["fore"], [0, 1, 0.5 * k])
        p["hand" + s] = hand
    return p


start = pose(56, 138)
end = pose(160, 160)
for k in start:
    if k not in ("kneeL", "ankleL", "toeL"):
        end[k] = start[k]
import math
n = [-math.sin(math.radians(TORSO)), math.cos(math.radians(TORSO))]           # out of the chest
a = [PELVIS[0] + n[0] * 11 + 16, PELVIS[1] + n[1] * 11 - 9]
b = [a[0] + 26, a[1] - 14]
props = [slab([a, b], -13, 13, 8),
         line([[(a[0] + b[0]) / 2, (a[1] + b[1]) / 2 + 4, 0], [136, 181, 0]], 6),
         line([[136, 181, 0], [160, 181, 0], [164, 104, 0]], 6),
         line([[161, 108, -18], [161, 108, 18]], 5),
         slab([[72, 181], [150, 181]], -16, 16, 4)]
load = {"type": "platform", "at": "ankleL", "offset": [-6, 2, 0], "angle": 80, "length": 24, "width": 18}
write("machine-glute-kickback", start, end, props, load, tempo=2.6)
