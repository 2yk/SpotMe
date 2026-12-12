"""Bodyweight squat: the goblet squat without the weight, the arms reaching forward for balance."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, write, base

_, b = base("goblet-squat")
start, end = b["start"], b["end"]
for p, a in ((start, 82), (end, 4)):                        # arms down when standing, forward at the bottom
    for s, z in (("L", 1), ("R", -1)):
        p["elbow" + s] = P(p["shoulder" + s], a, L["upper"], z * -4)
        p["hand" + s] = P(p["elbow" + s], a - 6, L["fore"], z * -4)
write("bodyweight-squat", start, end, [], None, tempo=2.8)
