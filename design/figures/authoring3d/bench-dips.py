"""Bench dips: sitting just off a bench, hands on its edge behind the hips, knees bent and heels on the floor;
lower the hips straight down until the upper arms are level, then press up."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write

TOP_Y = 130
HAND = [76, TOP_Y - 4, 17]
ANKLE = [135, 176, 9]


def pose(drop):
    pelvis = [89, TOP_Y - 3 + 29 * drop, 0]
    p = trunk(pelvis, -92, head_ang=-88)
    p["handL"] = list(HAND)
    p["elbowL"] = joint(p["shoulderL"], p["handL"], L["upper"], L["fore"], [-1, -0.15, 0.2])
    p["ankleL"] = list(ANKLE)
    p["toeL"] = [ANKLE[0] + 11, 169, 9]
    p["kneeL"] = joint(p["hipL"], p["ankleL"], L["thigh"], L["shin"], [0.2, -1, 0])
    return mirror(p)


start, end = pose(1), pose(0)
for k in ("handL", "handR", "ankleL", "ankleR", "toeL", "toeR", "kneeL", "kneeR"):
    end[k] = start[k]
props = [slab([[34, TOP_Y], [78, TOP_Y]], -26, 26, 7)]
for x in (40, 72):
    for z in (-22, 22):
        props.append(line([[x, TOP_Y + 3, z], [x, 181, z]], 5))
write("bench-dips", start, end, props, None, tempo=2.6, yaw=-15)
