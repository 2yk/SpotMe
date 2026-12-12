"""Incline push-up: hands on a bench, toes on the floor, body one line; chest to the bench edge and away."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write

TOP = 142
FOOT = 60
TOE = [48, 179]
ANKLE = [TOE[0] - L["foot"] * math.cos(math.radians(FOOT)), TOE[1] - L["foot"] * math.sin(math.radians(FOOT))]
BODY = L["torso"] + L["thigh"] + L["shin"]
HAND_Y = TOP - 7


def neck_at(y):
    return [ANKLE[0] + math.sqrt(BODY ** 2 - (ANKLE[1] - y) ** 2), y, 0]


HAND_X = neck_at(HAND_Y - 50)[0] + 6


def pose(neck_y):
    neck = neck_at(neck_y)
    tilt = math.degrees(math.atan2(ANKLE[1] - neck[1], neck[0] - ANKLE[0]))
    pelvis = P(neck, 180 - tilt, L["torso"])
    p = trunk(pelvis, -tilt, head_ang=-tilt + 8)
    p["kneeL"] = P(p["hipL"], 180 - tilt, L["thigh"])
    p["ankleL"] = P(p["kneeL"], 180 - tilt, L["shin"])
    p["toeL"] = P(p["ankleL"], FOOT, L["foot"])
    hand = [HAND_X, HAND_Y, 19]
    p["handL"] = hand
    p["elbowL"] = joint(p["shoulderL"], hand, L["upper"], L["fore"], [-1, 0.4, 1])
    return mirror(p)


start, end = pose(HAND_Y - 50), pose(HAND_Y - 20)
for k in ("ankleL", "toeL", "ankleR", "toeR", "handL", "handR"):
    end[k] = start[k]
props = [slab([[HAND_X - 8, TOP], [HAND_X + 30, TOP]], -26, 26, 7)]
for x in (HAND_X - 4, HAND_X + 26):
    for z in (-22, 22):
        props.append(line([[x, TOP + 3, z], [x, 181, z]], 5))
write("incline-push-up", start, end, props, None, tempo=2.6)
