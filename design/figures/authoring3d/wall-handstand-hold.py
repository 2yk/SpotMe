"""Wall handstand hold: upside down on straight arms, hands on the floor, the body nearly straight with the heels
resting on a wall behind. A hold."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write

FLOOR = 190
NECK = [108, FLOOR - 3.5 - 51.5, 0]
WALL = 142


def pose(dx):
    pelvis = P(NECK, -82, L["torso"])
    p = trunk(pelvis, 98, head_ang=104)
    p["neck"] = list(NECK)
    p["shoulderL"], p["shoulderR"] = [NECK[0], NECK[1], 15], [NECK[0], NECK[1], -15]
    p["head"] = P(NECK, 138, L["head"])
    for s, k in (("L", 1), ("R", -1)):
        p["hand" + s] = [NECK[0] + 3, FLOOR - 3.5, 17 * k]
        p["elbow" + s] = joint(p["shoulder" + s], p["hand" + s], L["upper"], L["fore"], [-1, 0, 0.3 * k])
        hip = p["hip" + s]
        p["knee" + s] = P(hip, -76, L["thigh"])
        p["ankle" + s] = P(p["knee" + s], -72, L["shin"])
        p["toe" + s] = P(p["ankle" + s], -95, L["foot"])
    p["pelvis"] = [p["pelvis"][0] + dx, p["pelvis"][1], p["pelvis"][2]]
    return p


start, end = pose(0), pose(2)
for k in end:
    if k != "pelvis":
        end[k] = start[k]
heel = start["ankleL"][0] + 8
props = [line([[heel, FLOOR, z], [heel, 8, z]], 5) for z in (-30, 30)]        # the wall as a frame, so it
props.append(line([[heel, 8, -30], [heel, 8, 30]], 5))                          # never covers the figure
write("wall-handstand-hold", start, end, props, None, tempo=4, floor=FLOOR, hold=True)
