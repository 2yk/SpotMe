"""Banded lateral walk: front view, a quarter squat with a band above the knees, stepping out wide and back in. The
band is two halves from the fixed point between the knees, so it stretches with the step."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write

PELVIS = [100, 116, 0]


def pose(wide, knee_dx):
    p = trunk(PELVIS, -90, left=[-1, 0, 0])
    for s, k in (("L", -1), ("R", 1)):
        p["ankle" + s] = [100 + k * wide, 175, 0]
        p["toe" + s] = along(p["ankle" + s], [k * 0.3, 0.3, 1], L["foot"])
        p["knee" + s] = joint(p["hip" + s], p["ankle" + s], L["thigh"], L["shin"], [k * 0.4, 0, 1])
        p["hand" + s] = [100 + k * 4, 80, 20]
        p["elbow" + s] = joint(p["shoulder" + s], p["hand" + s], L["upper"], L["fore"], [k, 1, 0])
    return p


start, end = pose(12, 0), pose(36, 0)
for k in end:
    if not k.startswith(("knee", "ankle", "toe")):
        end[k] = start[k]
mid = [(start["kneeL"][i] + start["kneeR"][i] + end["kneeL"][i] + end["kneeR"][i]) / 4 for i in range(3)]
load = [{"type": "band", "handle": "grip", "at": "kneeL", "anchor": mid},
        {"type": "band", "handle": "grip", "at": "kneeR", "anchor": mid}]
write("banded-lateral-walk", start, end, [], load, tempo=2.0, view="front")
