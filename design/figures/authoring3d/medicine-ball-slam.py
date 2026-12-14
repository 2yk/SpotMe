"""Medicine-ball slam: the ball reached high overhead, then thrown hard to the floor as the hips and knees fold."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write, base

ANKLE = [100, 176, 14]


def pose(up):
    pelvis = [98, 103, 0] if up else [78, 128, 0]
    p = trunk(pelvis, -94 if up else -36, head_ang=-92 if up else -18)
    p["ankleL"] = list(ANKLE)
    p["toeL"] = [ANKLE[0] + 12, 179, 16]
    p["kneeL"] = joint(p["hipL"], p["ankleL"], L["thigh"], L["shin"], [1, -0.3, 0.3])
    sh = p["shoulderL"]
    hand = [sh[0] + 21, sh[1] - 45, 8] if up else [sh[0] + 20, sh[1] + 45, 8]
    p["elbowL"] = joint(sh, hand, L["upper"], L["fore"], [0.4, 0, 1])
    p["handL"] = hand
    return mirror(p)


write("medicine-ball-slam", pose(True), pose(False), [], {"type": "held", "kind": "ball", "at": "hands"},
      tempo=1.6, yaw=24)
