"""Decline machine press: seated on the chest press with the seat high, the handles starting at the lower chest and
pressing down and forward."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, joint, trunk, mirror, write, base

ns, b = base("machine-chest-press")
PELVIS = ns["PELVIS"]
PIVOT = [56, 66, 30]


def pose(gx, gy):
    p = trunk(PELVIS, -93)
    p["ankleL"] = [112, 175, 11]
    p["toeL"] = [125, 175, 11]
    p["kneeL"] = joint(p["hipL"], p["ankleL"], L["thigh"], L["shin"], [1, -1, 0])
    hand = [gx, gy, 23]
    p["elbowL"] = joint(p["shoulderL"], hand, L["upper"], L["fore"], [-1, -0.1, 1])
    p["handL"] = hand
    return mirror(p)


load = {"type": "machine", "grips": ["handL", "handR"], "pivots": [PIVOT, [PIVOT[0], PIVOT[1], -PIVOT[2]]],
        "axis": [0, 1, 0], "length": 14}
props = [pr for pr in b["props"] if not (pr.get("line") and pr["line"][0][0] == ns["PIVOT"][0])]
for z in (-PIVOT[2], PIVOT[2]):
    props.append({"line": [[PIVOT[0], 181, z], [PIVOT[0], PIVOT[1], z]], "w": 5})
write("decline-machine-press", pose(93, 103), pose(114, 119), props, load, tempo=2.4)
