"""Burpee: from the crouch with both hands on the floor, jump up tall with the arms swung overhead. (The plank in
the middle can't be shown with two poses; hands on the floor and the jump are what tell a burpee.)"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write


def crouch():
    ankle = [86, 172, 9]
    p = trunk([80, 143, 0], -24, head_ang=-6)
    p["ankleL"] = ankle
    p["toeL"] = [ankle[0] + 11, 179, 9]
    p["kneeL"] = joint(p["hipL"], ankle, L["thigh"], L["shin"], [1, -0.7, 0])
    p["handL"] = [137, 176, 16]
    p["elbowL"] = joint(p["shoulderL"], p["handL"], L["upper"], L["fore"], [-0.6, -0.2, 0.8])
    return mirror(p)


def jump():
    p = trunk([104, 88, 0], -88)
    p["kneeL"] = P(p["hipL"], 90, L["thigh"])
    p["ankleL"] = P(p["kneeL"], 96, L["shin"])
    p["toeL"] = P(p["ankleL"], 62, L["foot"])
    p["elbowL"] = P(p["shoulderL"], -62, L["upper"], 4)
    p["handL"] = P(p["elbowL"], -80, L["fore"], -2)
    return mirror(p)


write("burpee", crouch(), jump(), [], None, tempo=1.8)
