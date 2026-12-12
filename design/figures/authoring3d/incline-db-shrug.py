"""Incline dumbbell shrug: chest on a 45 degree bench, arms hanging; shrug up and back toward the ears."""
import os, sys, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write

PELVIS = [78, 128, 0]
TORSO = -45


def pose(ang):
    p = trunk(PELVIS, TORSO, head_ang=TORSO - 6)
    p["kneeL"] = P(p["hipL"], 112, L["thigh"], 4)
    p["ankleL"] = P(p["kneeL"], 130, L["shin"])
    p["toeL"] = P(p["ankleL"], 25, L["foot"])
    a = math.radians(ang)                                   # the shoulder swings up the torso line, toward the ears
    t = [math.cos(math.radians(TORSO)), math.sin(math.radians(TORSO))]
    n_ = p["neck"]
    sh = [n_[0] + 15 * math.sin(a) * t[0], n_[1] + 15 * math.sin(a) * t[1], 15 * math.cos(a)]
    p["shoulderL"] = sh
    p["elbowL"] = P(sh, 91, L["upper"], 5)
    p["handL"] = P(p["elbowL"], 90, L["fore"], 2)
    return mirror(p)


start, end = pose(-24), pose(36)
for k in end:
    if not k.startswith(("shoulder", "elbow", "hand")):
        end[k] = start[k]
n = P([0, 0, 0], TORSO + 90, 1)                              # out of the chest
pad0 = [PELVIS[0] + n[0] * 12 + 4, PELVIS[1] + n[1] * 12 - 4]
pad1 = [pad0[0] + math.cos(math.radians(TORSO)) * 44, pad0[1] + math.sin(math.radians(TORSO)) * 44]
props = [slab([pad0, pad1], -10, 10, 7),
         line([[pad0[0] + 12, pad0[1] - 8, 0], [112, 181, 0]], 5),
         slab([[86, 181], [126, 181]], -12, 12, 4)]
write("incline-db-shrug", start, end, props, {"type": "dumbbells", "axis": [1, 0, 0]}, tempo=2.4, yaw=15)
