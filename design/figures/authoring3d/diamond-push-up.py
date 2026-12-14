"""Diamond push-up: a push-up with the hands together under the chest, elbows close to the ribs."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write, base

ns, b = base("push-up")


def pose(neck_y):
    ns["HAND_Z"] = 4
    p = ns["pose"](neck_y)
    for s, k in (("L", 1), ("R", -1)):
        hand = [ns["HAND_X"] - 3, ns["GROUND"], 4 * k]
        p["hand" + s] = hand
        p["elbow" + s] = joint(p["shoulder" + s], hand, L["upper"], L["fore"], [-1, -0.7, 0.6 * k])
    return p


write("diamond-push-up", pose(ns["GROUND"] - 49), pose(ns["GROUND"] - 17), [], None, tempo=2.6, yaw=38)
