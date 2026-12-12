"""Cable hip abduction: front view, a low pulley to one side; standing on the near leg of the column, the far leg
(strapped at the ankle) lifts out and away with the body upright. Also builds cable-hip-adduction."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write

PELVIS = [96, 103, 0]
LEFT = [-1, 0, 0]


def pose(leg, col_x, hand_side):
    """leg: the left leg's angle (90 down, more = out to the viewer's left). hand_side: the hand on the column."""
    p = trunk(PELVIS, -90, left=LEFT)
    p["kneeL"] = P(p["hipL"], leg, L["thigh"], 8)
    p["ankleL"] = P(p["kneeL"], leg, L["shin"], 8)
    p["toeL"] = along(p["ankleL"], [-0.1, 0.2, 1], L["foot"])
    p["kneeR"] = P(p["hipR"], 88, L["thigh"])
    p["ankleR"] = P(p["kneeR"], 92, L["shin"])
    p["toeR"] = along(p["ankleR"], [0.15, 0.1, 1], L["foot"])
    free = "L" if hand_side == "R" else "R"
    p["hand" + hand_side] = [col_x - 5 if hand_side == "R" else col_x + 5, 78, -4]
    p["elbow" + hand_side] = joint(p["shoulder" + hand_side], p["hand" + hand_side], L["upper"], L["fore"], [0, 1, -0.3])
    out = -1 if free == "L" else 1
    p["elbow" + free] = P(p["shoulder" + free], 90 - out * 14, L["upper"], 6)
    hip = p["hip" + free]
    p["hand" + free] = [hip[0] + out * 12, PELVIS[1] - 8, 6]
    p["elbow" + free] = joint(p["shoulder" + free], p["hand" + free], L["upper"], L["fore"], [out, 0, -0.5])
    return p


def build(fid, a, b, col_x, hand_side):
    start, end = pose(a, col_x, hand_side), pose(b, col_x, hand_side)
    for k in end:
        if k not in ("kneeL", "ankleL", "toeL"):
            end[k] = start[k]
    anchor = [col_x + (-6 if col_x > 100 else 6), 170, -10]
    props = [line([[col_x, 181, -10], [col_x, 24, -10]], 6), line([[col_x, 170, -10], anchor], 8),
             slab([[col_x - 12, 181], [col_x + 12, 181]], -22, 2, 4)]
    write(fid, start, end, props, {"type": "cable", "handle": "grip", "at": "ankleL", "anchor": anchor},
          tempo=2.6, view="front")


build("cable-hip-abduction", 84, 128, 148, "R")
