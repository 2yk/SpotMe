"""Rack pull: a deadlift that starts with the bar resting on the rack's pins just below the knees."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write, base

ANKLE = [106, 176, 12]
PIN_Y = 138


def pose(up):
    pelvis = [96, 103, 0] if up else [72, 111, 0]
    p = trunk(pelvis, -90 if up else -34, head_ang=-90 if up else -26)
    p["ankleL"] = list(ANKLE)
    p["toeL"] = [ANKLE[0] + 12.5, 179, 13]
    p["kneeL"] = joint(p["hipL"], p["ankleL"], L["thigh"], L["shin"], [1, -0.2, 0])
    sh = p["shoulderL"]
    hand = [sh[0] + 8, sh[1] + 51, 22] if up else [ANKLE[0] + 6, PIN_Y - 5, 22]
    p["elbowL"] = joint(sh, hand, L["upper"], L["fore"], [-1, 0, 0.2])
    p["handL"] = hand
    return mirror(p)


start, end = pose(False), pose(True)
props = []
for z in (-36, 36):
    props.append(line([[ANKLE[0] + 26, 181, z], [ANKLE[0] + 26, 60, z]], 5))
    props.append(line([[ANKLE[0] + 26, PIN_Y, z], [ANKLE[0] - 6, PIN_Y, z]], 4))
write("rack-pull", start, end, props, {"type": "bar", "length": 96, "plate": 17}, tempo=2.6, yaw=30)
