"""Short-lever Copenhagen: the Copenhagen plank with the top knee (not the ankle) on the bench, the shin beyond
it; easier on the groin."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, slab, line, write, base

_, b = base("copenhagen-plank")
start, end = b["start"], b["end"]
for p in (start, end):                                  # the bottom knee bent, its shin trailing
    p["ankleR"] = P(p["kneeR"], 118, L["shin"])
    p["toeR"] = P(p["ankleR"], 150, L["foot"])
kx, ky = start["kneeL"][0], start["kneeL"][1]
top = ky + 8
props = [slab([[kx - 13, top], [kx + 13, top]], -26, 26, 7)]
for x in (kx - 11, kx + 11):
    for z in (-23, 23):
        props.append(line([[x, top + 3, z], [x, 181, z]], 5))
write("short-lever-copenhagen", start, end, props, None, tempo=4, hold=True)
