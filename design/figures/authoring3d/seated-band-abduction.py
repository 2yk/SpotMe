"""Seated band abduction: the abductor machine's movement sitting on the edge of a bench, a band above the knees."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import slab, line, write, base

ns, _ = base("machine-hip-abduction")
pose, PELVIS = ns["pose"], ns["PELVIS"]
start, end = pose(12), pose(50)
for k in end:
    if not k.startswith(("knee", "ankle", "toe")):
        end[k] = start[k]
mid = [(start["kneeL"][i] + start["kneeR"][i] + end["kneeL"][i] + end["kneeR"][i]) / 4 for i in range(3)]
y = PELVIS[1] + 10
props = [slab([[60, y], [140, y]], -16, 8, 7)]
for x in (66, 134):
    for z in (-12, 4):
        props.append(line([[x, y + 3, z], [x, 181, z]], 5))
load = [{"type": "band", "handle": "grip", "at": "kneeL", "anchor": mid},
        {"type": "band", "handle": "grip", "at": "kneeR", "anchor": mid}]
write("seated-band-abduction", start, end, props, load, tempo=2.6, view="front")
