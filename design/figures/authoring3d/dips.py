"""Parallel bar dips: held up on straight arms between two bars, knees bent behind; lower until the upper arms are
about level with the bars, the chest leaning a little forward, and press back up."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write

BAR_Y, HAND_X, HAND_Z = 90, 100, 21


def pose(drop):
    bottom = drop > 0.5
    shoulder_y = BAR_Y - 51 + 33 * drop
    neck_x = HAND_X - 1 + 10 * drop
    lean = -87 + 17 * drop                                 # pelvis -> neck
    pelvis = P([neck_x, shoulder_y, 0], lean + 180, L["torso"])
    p = trunk(pelvis, lean, head_ang=lean + 6)
    p["kneeL"] = P(p["hipL"], 92 + 6 * drop, L["thigh"])
    p["ankleL"] = P(p["kneeL"], 172, L["shin"])
    p["toeL"] = P(p["ankleL"], 118, L["foot"])
    hand = [HAND_X, BAR_Y, HAND_Z]
    p["handL"] = hand
    p["elbowL"] = joint(p["shoulderL"], hand, L["upper"], L["fore"], [-1, -0.2, 0.35])
    return mirror(p)


start, end = pose(1), pose(0)
for k in ("handL", "handR"):
    end[k] = start[k]
props = []
for z in (-HAND_Z, HAND_Z):
    props.append(line([[64, BAR_Y + 4, z], [140, BAR_Y + 4, z]], 6))       # the bar
    props.append(line([[134, BAR_Y + 6, z], [134, 181, z]], 5))            # its upright
    props.append(line([[120, 181, z], [150, 181, z]], 5))
props.append(line([[134, 181, -HAND_Z], [134, 181, HAND_Z]], 5))
write("dips", start, end, props, None, tempo=2.8, yaw=0)
