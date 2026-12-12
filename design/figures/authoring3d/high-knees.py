"""High knees: running on the spot, each knee driving up to hip height in turn, the arms pumping opposite."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write

PELVIS = [100, 101, 0]


def pose(lead):
    p = trunk(PELVIS, -86)
    for s, z in (("L", 1), ("R", -1)):
        hip = p["hip" + s]
        if s == lead:
            p["knee" + s] = P(hip, 2, L["thigh"])
            p["ankle" + s] = P(p["knee" + s], 100, L["shin"])
            p["toe" + s] = P(p["ankle" + s], 45, L["foot"])
            p["elbow" + s] = P(p["shoulder" + s], 128, L["upper"], z * 3)     # same side arm back
            p["hand" + s] = P(p["elbow" + s], 62, L["fore"])
        else:
            p["knee" + s] = P(hip, 90, L["thigh"])
            p["ankle" + s] = P(p["knee" + s], 93, L["shin"])
            p["toe" + s] = P(p["ankle" + s], 24, L["foot"])
            p["elbow" + s] = P(p["shoulder" + s], 55, L["upper"], z * 3)      # arm forward and up
            p["hand" + s] = P(p["elbow" + s], -42, L["fore"])
    return p


write("high-knees", pose("L"), pose("R"), [], None, tempo=0.8, yaw=18)
