"""Front squat: the bar resting on the front of the shoulders, elbows high, the torso staying upright."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write, base

ANKLE = [106, 176, 12]
BAR = [11, 3, 0]


def pose(deep):
    pelvis = [80, 146, 0] if deep else [101, 103, 0]
    p = trunk(pelvis, -76 if deep else -90, head_ang=-84 if deep else -90)
    p["ankleL"] = list(ANKLE)
    p["toeL"] = along(ANKLE, [1, 0.25, 0.3], L["foot"])
    p["kneeL"] = joint(p["hipL"], p["ankleL"], L["thigh"], L["shin"], [1, -0.25, 0.4])
    bar = [p["neck"][i] + BAR[i] for i in range(3)]
    sh = p["shoulderL"]
    p["handL"] = [bar[0] - 1, bar[1], 19]
    p["elbowL"] = joint(sh, p["handL"], L["upper"], L["fore"], [1, 0.35, 0.2])
    return mirror(p)


start, end = pose(False), pose(True)
for k in ("ankleL", "ankleR", "toeL", "toeR"):
    end[k] = start[k]
write("front-squat", start, end, [], {"type": "bar", "at": "neck", "offset": BAR, "length": 96, "plate": 14},
      tempo=2.8, yaw=28)
