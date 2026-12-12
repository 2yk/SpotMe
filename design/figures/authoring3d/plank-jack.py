"""Plank jack: a high plank; the feet jump wide apart and back together, hips level. Opened at an angle so the
feet can be seen spreading."""
import os, sys, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write

GROUND = 177.5
HAND_X = 146
BODY = L["torso"] + L["thigh"] + L["shin"]
NECK = [HAND_X, GROUND - L["upper"] - L["fore"] + 1, 0]
ANKLE_Y = 167
TILT = math.degrees(math.asin((ANKLE_Y - NECK[1]) / BODY))
PELVIS = P(NECK, 180 - TILT, L["torso"])


def pose(spread):
    p = trunk(PELVIS, -TILT, head_ang=-TILT + 10)
    p["neck"] = list(NECK)
    p["shoulderL"], p["shoulderR"] = [NECK[0], NECK[1], 15], [NECK[0], NECK[1], -15]
    for s, k in (("L", 1), ("R", -1)):
        p["hand" + s] = [NECK[0], GROUND, 16 * k]
        p["elbow" + s] = joint(p["shoulder" + s], p["hand" + s], L["upper"], L["fore"], [-1, 0, 0])
        hip = p["hip" + s]
        ankle = [PELVIS[0] - 66, ANKLE_Y, spread * k]
        p["ankle" + s] = along(hip, [ankle[i] - hip[i] for i in range(3)], L["thigh"] + L["shin"])
        p["knee" + s] = along(hip, [ankle[i] - hip[i] for i in range(3)], L["thigh"])
        p["toe" + s] = P(p["ankle" + s], 112, L["foot"])
    return p


start, end = pose(6), pose(40)
write("plank-jack", start, end, [], None, tempo=0.9, yaw=-35)
