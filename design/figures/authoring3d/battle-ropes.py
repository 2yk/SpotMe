"""Battle ropes: a quarter squat facing the anchor, a rope end in each hand, the arms whipping up and down in
turn."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write

PELVIS = [62, 128, 0]
ANKLE = [72, 176, 13]
ANCHOR = [184, 176, 0]


def pose(up):
    p = trunk(PELVIS, -68, head_ang=-76)
    p["ankleL"] = list(ANKLE)
    p["toeL"] = [ANKLE[0] + 12.5, 179, 14]
    p["kneeL"] = joint(p["hipL"], p["ankleL"], L["thigh"], L["shin"], [1, -0.3, 0])
    for k in ("knee", "ankle", "toe"):
        x, y, z = p[k + "L"]
        p[k + "R"] = [x, y, -z]
    for s, z in (("L", 1), ("R", -1)):
        high = (s == "L") == up
        p["elbow" + s] = P(p["shoulder" + s], 36 if high else 106, L["upper"], z * 4)
        p["hand" + s] = P(p["elbow" + s], -46 if high else 62, L["fore"], z * -2)
    return p


start, end = pose(True), pose(False)
load = [{"type": "cable", "handle": "grip", "at": "handL", "anchor": [ANCHOR[0], ANCHOR[1], 8]},
        {"type": "cable", "handle": "grip", "at": "handR", "anchor": [ANCHOR[0], ANCHOR[1], -8]}]
props = [line([[ANCHOR[0], 168, 0], [ANCHOR[0], 181, 0]], 9)]
write("battle-ropes", start, end, props, load, tempo=0.9, yaw=28)
