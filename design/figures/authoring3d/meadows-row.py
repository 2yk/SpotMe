"""Meadows row: staggered stance beside a landmine, hinged over, the near hand rows the end of the bar to the hip.
The bar pivots on the floor; a plate sits by the hand."""
import os, sys, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write

PELVIS = [70, 112, 0]
TORSO = -16
PIVOT = [182, 176, 20]


def pose(pulled):
    p = trunk(PELVIS, TORSO, head_ang=-6)
    p["ankleL"] = [50, 176, 14]
    p["toeL"] = P(p["ankleL"], 6, L["foot"])
    p["kneeL"] = joint(p["hipL"], p["ankleL"], L["thigh"], L["shin"], [1, 0, 0])
    p["ankleR"] = [108, 176, -14]
    p["toeR"] = P(p["ankleR"], 8, L["foot"])
    p["kneeR"] = joint(p["hipR"], p["ankleR"], L["thigh"], L["shin"], [1, -0.5, 0])
    p["handR"] = [p["kneeR"][0] + 4, p["kneeR"][1] - 6, -12]                  # forearm on the front knee
    p["elbowR"] = joint(p["shoulderR"], p["handR"], L["upper"], L["fore"], [-0.4, 1, 0])
    sh = p["shoulderL"]
    if pulled:
        p["handL"] = [PELVIS[0] + 22, PELVIS[1] + 6, 20]
        p["elbowL"] = joint(sh, p["handL"], L["upper"], L["fore"], [-0.5, -1, 0.3])
    else:
        dz = 20 - sh[2]
        p["handL"] = [sh[0] + 3, sh[1] + math.sqrt(50.5 ** 2 - dz ** 2 - 9), 20]
        p["elbowL"] = joint(sh, p["handL"], L["upper"], L["fore"], [-1, 0, 0])
    return p


start, end = pose(False), pose(True)
for k in ("kneeL", "ankleL", "toeL", "kneeR", "ankleR", "toeR", "handR", "elbowR"):
    end[k] = start[k]
props = [line([[PIVOT[0] - 6, 181, PIVOT[2]], [PIVOT[0] + 6, 181, PIVOT[2]]], 8)]
load = [{"type": "machine", "grips": ["handL"], "pivots": [PIVOT], "axis": [1, 0.3, 0], "length": 14},
        {"type": "held", "kind": "plate", "at": "handL", "offset": [11, 3, 0], "axis": [1, 0.3, 0]}]
write("meadows-row", start, end, props, load, tempo=2.6, yaw=-20)
