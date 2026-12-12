"""Behind-the-back wrist curl: standing, a barbell held behind the thighs, palms back; the wrists curl the bar
back and up. No wrist joint, so the forearms swing a little with it."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write

PELVIS = [100, 103, 0]


def pose(fore):
    p = trunk(PELVIS, -90)
    p["kneeL"] = P(p["hipL"], 88, L["thigh"])
    p["ankleL"] = P(p["kneeL"], 92, L["shin"])
    p["toeL"] = P(p["ankleL"], 8, L["foot"])
    p["elbowL"] = P(p["shoulderL"], 102, L["upper"], 2)
    p["handL"] = P(p["elbowL"], fore, L["fore"], 1)
    return mirror(p)


start, end = pose(98), pose(132)
for k in end:
    if not k.startswith("hand"):
        end[k] = start[k]
write("behind-the-back-wrist-curl", start, end, [], {"type": "bar", "length": 88, "plate": 12}, tempo=2.2, yaw=-35)
