"""Knee push-up: a push-up from the knees, feet lifted behind; body one line from knees to head."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write

GROUND = 177.5
KNEE = [70, GROUND, 9]
BODY = L["torso"] + L["thigh"]


def neck_at(y):
    return [KNEE[0] + math.sqrt(BODY ** 2 - (KNEE[1] - y) ** 2), y, 0]


HAND_X = neck_at(GROUND - 51)[0] - 1


def pose(neck_y):
    neck = neck_at(neck_y)
    tilt = math.degrees(math.atan2(KNEE[1] - neck[1], neck[0] - KNEE[0]))
    pelvis = P(neck, 180 - tilt, L["torso"])
    p = trunk(pelvis, -tilt, head_ang=-tilt + 8)
    p["kneeL"] = P(p["hipL"], 180 - tilt, L["thigh"])
    p["ankleL"] = P(p["kneeL"], 215, L["shin"])
    p["toeL"] = P(p["ankleL"], 190, L["foot"])
    hand = [HAND_X, GROUND, 19]
    p["handL"] = hand
    p["elbowL"] = joint(p["shoulderL"], hand, L["upper"], L["fore"], [-1, -0.6, 1.1])
    return mirror(p)


start, end = pose(GROUND - 51), pose(GROUND - 17)
for k in ("kneeL", "ankleL", "toeL", "kneeR", "ankleR", "toeR", "handL", "handR"):
    end[k] = start[k]
write("knee-push-up", start, end, [slab([[52, 181], [88, 181]], -16, 16, 4)], None, tempo=2.6)
