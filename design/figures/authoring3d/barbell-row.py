"""Bent-over barbell row: hinged at the hips with a flat back, the bar pulled from arm's length to the belly."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write, base

PELVIS = [72, 112, 0]
ANKLE = [92, 176, 11]


def pose(up):
    p = trunk(PELVIS, -28, head_ang=-22)
    p["ankleL"] = list(ANKLE)
    p["toeL"] = [ANKLE[0] + 12.5, 179, 12]
    p["kneeL"] = joint(p["hipL"], p["ankleL"], L["thigh"], L["shin"], [1, -0.3, 0])
    sh = p["shoulderL"]
    if up:
        hand = [p["pelvis"][0] + 30, p["pelvis"][1] + 2, 21]
        p["elbowL"] = joint(sh, hand, L["upper"], L["fore"], [-1, -0.8, 0.3])
    else:
        hand = [sh[0] + 3, sh[1] + 51, 21]
        p["elbowL"] = joint(sh, hand, L["upper"], L["fore"], [-1, 0, 0.2])
    p["handL"] = hand
    return mirror(p)


write("barbell-row", pose(False), pose(True), [], {"type": "bar", "length": 92, "plate": 15}, tempo=2.6, yaw=28)
