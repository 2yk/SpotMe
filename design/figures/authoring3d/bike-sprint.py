"""Bike sprint: on a stationary bike, leaning low to the handlebars, pedalling hard: one pedal up as the other
goes down."""
import os, sys, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write

PELVIS = [66, 100, 0]
CRANK = [92, 154]
R = 16
BAR = [127, 90]
WHEEL = [140, 154]


def pose(top):
    p = trunk(PELVIS, -38, head_ang=-30)
    for s, z in (("L", 1), ("R", -1)):
        a = math.radians(-70 if s == top else 110)
        ankle = [CRANK[0] + R * math.cos(a) - 4, CRANK[1] + R * math.sin(a) - 4, 10 * z]
        p["ankle" + s] = ankle
        p["toe" + s] = P(ankle, 16, L["foot"])
        p["knee" + s] = joint(p["hip" + s], ankle, L["thigh"], L["shin"], [1, -0.7, 0])
        hand = [BAR[0], BAR[1], 12 * z]
        p["hand" + s] = hand
        p["elbow" + s] = joint(p["shoulder" + s], hand, L["upper"], L["fore"], [-0.2, 1, 0.35 * z])
    return p


start, end = pose("L"), pose("R")
for k in ("shoulderL", "shoulderR", "handL", "handR", "elbowL", "elbowR"):
    end[k] = start[k]
props = [{"line": [[WHEEL[0] + 24 * math.cos(math.radians(d)), WHEEL[1] + 24 * math.sin(math.radians(d)), 0]
                   for d in range(0, 361, 20)], "w": 5},                                   # flywheel
         line([[CRANK[0], CRANK[1], 0], [WHEEL[0], WHEEL[1], 0]], 6),
         line([[CRANK[0], CRANK[1], 0], [68, 110, 0]], 6),                                  # seat tube
         slab([[58, 109], [78, 109]], -7, 7, 7),                                            # saddle
         line([[CRANK[0], CRANK[1], 0], [118, 112, 0], [BAR[0], BAR[1] + 4, 0]], 6),        # handlebar post
         line([[118, 112, 0], [WHEEL[0], WHEEL[1], 0]], 6),
         line([[BAR[0], BAR[1] + 3, -16], [BAR[0], BAR[1] + 3, 16]], 6),                    # bars
         line([[CRANK[0], CRANK[1], 0], [CRANK[0], 180, 0]], 6),
         line([[52, 180, 0], [166, 180, 0]], 6)]                                            # base
load = {"type": "platform", "at": "ankleL", "offset": [3, 5, 0], "angle": 0, "length": 13, "width": 8}
load = [load, {"type": "platform", "at": "ankleR", "offset": [3, 5, 0], "angle": 0, "length": 13, "width": 8}]
write("bike-sprint", start, end, props, load, tempo=0.8)
