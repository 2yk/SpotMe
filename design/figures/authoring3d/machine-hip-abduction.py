"""Hip abductor machine: seated with the back on the pad, seen from the front. A pad outside each knee; the knees
push apart from together to wide, the feet riding their plates."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write

PELVIS = [100, 128, 0]
NARROW, WIDE = 6, 58          # degrees each thigh opens from straight ahead
ADDUCT = False


def pose(open_):
    import math
    p = trunk(PELVIS, -90, left=[-1, 0, 0])
    for s, k in (("L", -1), ("R", 1)):
        hip = p["hip" + s]
        a = math.radians(open_)
        knee = along(hip, [k * math.sin(a), 0.02, math.cos(a)], L["thigh"])
        ankle = along(knee, [k * 0.08, 1, 0.12], L["shin"])
        p["knee" + s], p["ankle" + s] = knee, ankle
        p["toe" + s] = along(ankle, [k * 0.25, 0.15, 1], L["foot"])
        hand = [hip[0] + k * 14, 131, 6]                       # hands on the seat handles
        p["hand" + s] = hand
        p["elbow" + s] = joint(p["shoulder" + s], hand, L["upper"], L["fore"], [k, 0, -0.4])
    return p


def build(fid, start_open, end_open, inside):
    start, end = pose(start_open), pose(end_open)
    for k in end:
        if not k.startswith(("knee", "ankle", "toe")):
            end[k] = start[k]
    y = PELVIS[1] + 10
    props = [slab([[72, y], [128, y]], -8, 14, 7),                                  # seat
             slab([[86, 70], [114, 70]], -14, -10, 8), line([[86, 70, -12], [86, y, -12]], 6),
             line([[114, 70, -12], [114, y, -12]], 6),                              # back pad
             line([[100, y + 3, 0], [100, 181, 0]], 7), line([[70, 181, 0], [130, 181, 0]], 5)]
    push = 8 if inside else -8
    load = [{"type": "pad", "at": "kneeL", "offset": [push, -2, -2], "length": 16, "w": 9},
            {"type": "pad", "at": "kneeR", "offset": [-push, -2, -2], "length": 16, "w": 9}]
    write(fid, start, end, props, load, tempo=2.8, view="front", yaw=0)


build("machine-hip-abduction", NARROW, WIDE, False)
