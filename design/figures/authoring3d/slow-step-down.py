"""Slow step-down: standing on a low box on the near leg, the far leg hanging off its front edge; bend the
standing knee and sit the hips back until the free heel touches the floor, slowly, then stand."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write

TOP = 160                               # box top surface
ANKLE = [104, TOP - 5.5, 9]


def pose(px, py, torso, free, arm):
    p = trunk([px, py, 0], torso)
    p["ankleL"] = list(ANKLE)
    p["toeL"] = [ANKLE[0] + 12.8, TOP - 3, 9]
    p["kneeL"] = joint(p["hipL"], p["ankleL"], L["thigh"], L["shin"], [1, -0.3, 0])
    p["ankleR"] = list(free)
    p["kneeR"] = joint(p["hipR"], p["ankleR"], L["thigh"], L["shin"], [1, 0, 0])
    p["toeR"] = P(p["ankleR"], -18, L["foot"])
    for s, z in (("L", 1), ("R", -1)):
        p["elbow" + s] = P(p["shoulder" + s], arm, L["upper"], z * -5)
        p["hand" + s] = P(p["elbow" + s], arm - 8, L["fore"], z * -5)
    return p


start = pose(103, 83, -88, [128, 150, -9], 62)          # standing tall, free foot just off the box edge
end = pose(90, 110, -66, [123, 175, -9], 8)             # heel to the floor, hips back, arms forward
for k in ("ankleL", "toeL"):
    end[k] = start[k]
props = [slab([[72, 181], [72, TOP], [116, TOP], [116, 181]], -22, 22, 6)]
write("slow-step-down", start, end, props, None, tempo=3.6)
