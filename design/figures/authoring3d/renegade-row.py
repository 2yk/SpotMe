"""Renegade row: a plank on two dumbbells, one rowed to the hip while the other arm holds the body still."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write, base

ns, b = base("push-up")
ns["HAND_Z"] = 17
TOP = ns["pose"](ns["GROUND"] - 54)


def pose(row):
    p = {k: list(v) for k, v in TOP.items()}
    for s, k in (("L", 1), ("R", -1)):
        hand = [ns["HAND_X"], ns["GROUND"] - 6, 17 * k]
        p["hand" + s] = hand
        p["elbow" + s] = joint(p["shoulder" + s], hand, L["upper"], L["fore"], [-1, 0, 0.3 * k])
    if row:
        hip = p["hipL"]
        hand = [hip[0] + 24, hip[1] + 8, 19]
        p["handL"] = hand
        p["elbowL"] = joint(p["shoulderL"], hand, L["upper"], L["fore"], [-1, -1, 0.4])
    return p


write("renegade-row", pose(False), pose(True), [], {"type": "dumbbells", "axis": [1, 0, 0]}, tempo=2.2, yaw=32)
