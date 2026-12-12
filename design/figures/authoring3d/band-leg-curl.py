"""Band leg curl: face down on a mat, a band from a low anchor past the feet to the ankles; the heels curl to the
glutes."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, joint, trunk, mirror, slab, line, write

PELVIS = [88, 170, 0]
ANCHOR = [186, 172, 0]


def pose(bend):
    p = trunk(PELVIS, 182, head_ang=192)
    hand = [22, 176, 8]
    p["elbowL"] = [p["shoulderL"][0] - 12, 176.5, 25]
    p["elbowL"] = joint(p["shoulderL"], hand, L["upper"], L["fore"], [0, 0.3, 1])
    p["handL"] = hand
    p["kneeL"] = P(p["hipL"], 6, L["thigh"])
    p["ankleL"] = P(p["kneeL"], 2 - bend, L["shin"])
    p["toeL"] = P(p["ankleL"], 40 - bend, L["foot"])
    return mirror(p)


start, end = pose(0), pose(112)
for k in end:
    if not k.startswith(("ankle", "toe")):
        end[k] = start[k]
props = [slab([[18, 181], [150, 181]], -22, 22, 4), line([[ANCHOR[0], 160, 0], [ANCHOR[0], 181, 0]], 8)]
load = [{"type": "band", "handle": "grip", "at": "ankleL", "anchor": [ANCHOR[0], ANCHOR[1], 7]},
        {"type": "band", "handle": "grip", "at": "ankleR", "anchor": [ANCHOR[0], ANCHOR[1], -7]}]
write("band-leg-curl", start, end, props, load, tempo=2.6)
