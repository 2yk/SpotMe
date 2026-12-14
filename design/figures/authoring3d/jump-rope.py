"""Jump rope: small hops on the balls of the feet, elbows at the sides, the rope passing under."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write, base

def pose(air):
    lift = 11 if air else 0
    p = trunk([100, 104 - lift, 0], -90)
    p["ankleL"] = [101, 173 - lift, 10]
    p["toeL"] = [112, 179 - lift, 11]
    p["kneeL"] = joint(p["hipL"], p["ankleL"], L["thigh"], L["shin"], [1, 0, 0])
    sh = p["shoulderL"]
    p["elbowL"] = P(sh, 92, L["upper"], 22)
    p["handL"] = P(p["elbowL"], 18, L["fore"], 30)
    return mirror(p)


start, end = pose(False), pose(True)
ROPE = [108, 180]
load = [{"type": "cable", "handle": "grip", "at": "handL", "anchor": [ROPE[0], ROPE[1], 0]},
        {"type": "cable", "handle": "grip", "at": "handR", "anchor": [ROPE[0], ROPE[1], 0]}]
write("jump-rope", start, end, [], load, tempo=0.7, yaw=50)
