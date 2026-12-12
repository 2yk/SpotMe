"""Manual neck resistance: standing tall, one hand on the forehead; the head presses forward into it while the
hand resists, a small nod. (The plan does it in four directions; this shows the front.)"""
import os, sys, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write

PELVIS = [96, 103, 0]


def pose(nod):
    p = trunk(PELVIS, -90)
    p["kneeL"] = P(p["hipL"], 88, L["thigh"])
    p["ankleL"] = P(p["kneeL"], 92, L["shin"])
    p["toeL"] = P(p["ankleL"], 6, L["foot"])
    p["head"] = P(p["neck"], nod, L["head"])
    hand = [p["head"][0] + 11, p["head"][1] - 4, 2]
    p["handL"] = hand
    p["elbowL"] = joint(p["shoulderL"], hand, L["upper"], L["fore"], [1, 0.7, 0.3])
    p["elbowR"] = P(p["shoulderR"], 90, L["upper"], -3)
    p["handR"] = P(p["elbowR"], 90, L["fore"], -2)
    for k in ("knee", "ankle", "toe"):
        x, y, z = p[k + "L"]
        p[k + "R"] = [x, y, -z]
    return p


start, end = pose(-96), pose(-68)
for k in end:
    if k not in ("head", "handL", "elbowL"):
        end[k] = start[k]
write("manual-neck-resistance", start, end, [], None, tempo=3.6, yaw=15)
