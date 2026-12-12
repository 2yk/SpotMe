"""Dumbbell shrug: standing tall, a dumbbell at each side, arms long; the shoulders rise straight up toward the
ears and come down. Seen from the front, where the lift of the shoulders shows. Also builds the shrug variants."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write

PELVIS = [100, 101, 0]
LOW, HIGH = -24, 38         # shoulder line under, then over, the neck (degrees); the collarbone keeps its length


def pose(ang, lean, hand_dx, hand_z):
    import math
    a = math.radians(ang)
    p = trunk(PELVIS, -90, left=[-1, 0, 0])
    for s, k in (("L", -1), ("R", 1)):
        hip = p["hip" + s]
        p["ankle" + s] = [hip[0] + k * 3, 175, -2]
        p["toe" + s] = along(p["ankle" + s], [k * 0.15, 0.3, 1], L["foot"])
        p["knee" + s] = joint(hip, p["ankle" + s], L["thigh"], L["shin"], [0, 0, 1])
        n = p["neck"]
        sh = [n[0] + k * 15 * math.cos(a), n[1] - 15 * math.sin(a), n[2]]
        p["shoulder" + s] = sh
        hand = [PELVIS[0] + k * hand_dx, sh[1] + 50, hand_z]
        p["hand" + s] = hand
        p["elbow" + s] = joint(sh, hand, L["upper"], L["fore"], [k, 0, -0.3])
    return p


def build(fid, load, hand_dx=21, hand_z=0, props=(), yaw=0):
    start, end = pose(LOW, 0, hand_dx, hand_z), pose(HIGH, 0, hand_dx, hand_z)
    for k in end:
        if not k.startswith(("shoulder", "elbow", "hand")):
            end[k] = start[k]
    write(fid, start, end, list(props), load, tempo=2.4, view="front", yaw=yaw)


if __name__ == "__main__":
    build("db-shrug", {"type": "dumbbells", "axis": [0, 0, 1]}, yaw=20)
