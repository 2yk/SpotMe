"""Farmer carry: walking tall with a heavy dumbbell in each hand, short quick steps (the legs swap; the body and
arms stay still). Also the walk the other carries use."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write

PELVIS = [100, 105, 0]
STRIDE = 17


def legs(p, forward):
    """forward: which leg is in front."""
    for s, z in (("L", 9), ("R", -9)):
        front = s == forward
        x = PELVIS[0] + (STRIDE if front else -STRIDE)
        p["ankle" + s] = [x, 175.5 if front else 172, z]
        p["knee" + s] = joint(p["hip" + s], p["ankle" + s], L["thigh"], L["shin"], [1, 0, 0])
        p["toe" + s] = P(p["ankle" + s], -8 if front else 32, L["foot"])


def walk(arms):
    out = []
    for forward in ("L", "R"):
        p = trunk(PELVIS, -90)
        legs(p, forward)
        arms(p)
        out.append(p)
    return out


def hang(p, s, z):
    p["elbow" + s] = P(p["shoulder" + s], 90, L["upper"], z * 3)
    p["hand" + s] = P(p["elbow" + s], 90, L["fore"], z * 2)


def dumbbell(hand, long_=18, plates=8):
    """One dumbbell along x in one hand: a handle and a plate at each end."""
    return [{"type": "machine", "grips": [hand], "axis": [1, 0, 0], "length": long_},
            {"type": "held", "kind": "plate", "at": hand, "offset": [plates, 0, 0], "axis": [1, 0, 0]},
            {"type": "held", "kind": "plate", "at": hand, "offset": [-plates, 0, 0], "axis": [1, 0, 0]}]


def farmer(p):
    hang(p, "L", 1)
    hang(p, "R", -1)


if __name__ == "__main__":
    start, end = walk(farmer)
    write("farmers-carry", start, end, [], dumbbell("handL") + dumbbell("handR"), tempo=1.4, yaw=25)
