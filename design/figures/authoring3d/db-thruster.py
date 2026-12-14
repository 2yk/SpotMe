"""Dumbbell thruster: a front squat with the dumbbells at the shoulders that drives straight into an overhead press."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write, base

ANKLE = [106, 176, 12]


def pose(up):
    pelvis = [100, 103, 0] if up else [80, 146, 0]
    p = trunk(pelvis, -90 if up else -74, head_ang=-90 if up else -82)
    p["ankleL"] = list(ANKLE)
    p["toeL"] = along(ANKLE, [1, 0.25, 0.3], L["foot"])
    p["kneeL"] = joint(p["hipL"], p["ankleL"], L["thigh"], L["shin"], [1, -0.25, 0.4])
    sh = p["shoulderL"]
    hand = [sh[0] + 17, sh[1] - 47, 19] if up else [sh[0] + 12, sh[1] - 4, 21]
    p["elbowL"] = joint(sh, hand, L["upper"], L["fore"], [0.4, 0.3, 1] if up else [0.6, 1, 0.4])
    p["handL"] = hand
    return mirror(p)


start, end = pose(False), pose(True)
for k in ("ankleL", "ankleR", "toeL", "toeR"):
    end[k] = start[k]
write("db-thruster", start, end, [], {"type": "dumbbells", "axis": [1, 0, 0]}, tempo=2.2, yaw=30)
