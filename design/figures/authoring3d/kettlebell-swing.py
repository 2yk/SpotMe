"""Kettlebell swing: hinged with the bell back between the legs, then the hips snap through and it flies to chest height."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write, base

ANKLE = [106, 176, 14]


def pose(up):
    pelvis = [100, 103, 0] if up else [78, 114, 0]
    p = trunk(pelvis, -92 if up else -32, head_ang=-90 if up else -20)
    p["ankleL"] = list(ANKLE)
    p["toeL"] = [ANKLE[0] + 12, 179, 17]
    p["kneeL"] = joint(p["hipL"], p["ankleL"], L["thigh"], L["shin"], [1, -0.3, 0.3])
    sh = p["shoulderL"]
    hand = [sh[0] + 50, sh[1] + 4, 4] if up else [sh[0] - 27, sh[1] + 42, 4]
    p["elbowL"] = joint(sh, hand, L["upper"], L["fore"], [0, 0.4, 1] if up else [-0.3, 0, 1])
    p["handL"] = hand
    return mirror(p)


write("kettlebell-swing", pose(False), pose(True), [],
      {"type": "held", "kind": "kettlebell", "at": "hands", "axis": [0, 0, 1]}, tempo=1.8, yaw=22)
