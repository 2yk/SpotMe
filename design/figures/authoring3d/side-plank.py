"""Side plank: side-plank-with-reach held still, the top hand resting on the hip."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, joint, write, base

_, b = base("side-plank-with-reach")
start = b["start"]
hip = start["hipL"]
start["handL"] = [hip[0] + 4, hip[1] - 4, 8]
start["elbowL"] = joint(start["shoulderL"], start["handL"], L["upper"], L["fore"], [0, -1, 0.6])
end = dict(start)
for k in ("pelvis", "hipL", "hipR"):
    end[k] = [start[k][0], start[k][1] - 2, start[k][2]]
write("side-plank", start, end, [], None, tempo=4, hold=True)
