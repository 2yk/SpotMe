"""Cable internal rotation: the arm nearest the pulley, elbow pinned, turns the forearm in across the belly."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write, base

PELVIS = [100, 103, 0]
LEFT = [-1, 0, 0]
COL = [176, 6]


def pose(deg):
    p = trunk(PELVIS, -90, left=LEFT)
    for s, dx in (("L", -1), ("R", 1)):
        p["knee" + s] = P(p["hip" + s], 90 + 2 * dx, L["thigh"])
        p["ankle" + s] = P(p["knee" + s], 90 - 2 * dx, L["shin"])
        p["toe" + s] = along(p["ankle" + s], [0.25 * dx, 0, 1], L["foot"])
    sh = p["shoulderR"]
    p["elbowR"] = [sh[0] - 3, sh[1] + 26.5, 3]
    a = math.radians(deg)
    p["handR"] = along(p["elbowR"], [math.cos(a), 0, math.sin(a)], L["fore"])
    p["handL"] = [p["hipL"][0] - 5, p["hipL"][1] - 6, 4]
    p["elbowL"] = joint(p["shoulderL"], p["handL"], L["upper"], L["fore"], [-1, 0, -0.4])
    return p


start, end = pose(30), pose(140)
for k in start:
    if k != "handR":
        end[k] = start[k]
ANCHOR = [COL[0] - 5, start["elbowR"][1], COL[1]]
props = [line([[COL[0], 181, COL[1]], [COL[0], 22, COL[1]]], 6),
         line([[COL[0], ANCHOR[1], COL[1]], ANCHOR], 8),
         slab([[COL[0] - 10, 181], [COL[0] + 10, 181]], COL[1] - 10, COL[1] + 10, 4)]
write("cable-internal-rotation", start, end, props,
      {"type": "cable", "handle": "grip", "at": "handR", "anchor": ANCHOR}, tempo=2.6, view="front", yaw=10)
