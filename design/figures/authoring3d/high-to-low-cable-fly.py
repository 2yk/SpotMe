"""High-to-low cable fly: standing between two high pulleys, leaning a little, the hands sweep from high and wide
down and together in front of the hips."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import line, slab, write, base

ns, _ = base("low-to-high-cable-fly")
pose = ns["pose"]
ANCHOR = [16, 16, -14]
start = pose([-42, -6, -4], [-0.4, 0.5, -1])
end = pose([-5, 44, 24], [-1, 0.3, -0.2])
for k in ("ankleL", "toeL", "kneeL", "ankleR", "toeR", "kneeR"):
    end[k] = start[k]
props = []
for s in (1, -1):
    px = 100 + s * (ANCHOR[0] - 100)
    props.append(slab([[px - 5, 181], [px + 5, 181]], ANCHOR[2] - 6, ANCHOR[2] + 6, 4))
    props.append(line([[px, 181, ANCHOR[2]], [px, ANCHOR[1] - 4, ANCHOR[2]]], 6))
load = [{"type": "cable", "handle": "grip", "at": "handL", "anchor": ANCHOR},
        {"type": "cable", "handle": "grip", "at": "handR", "anchor": [200 - ANCHOR[0], ANCHOR[1], ANCHOR[2]]}]
write("high-to-low-cable-fly", start, end, props, load, tempo=2.6, view="front")
