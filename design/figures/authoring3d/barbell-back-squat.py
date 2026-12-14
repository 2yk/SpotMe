"""Barbell back squat: the bar across the upper back, from standing to thighs parallel, chest up."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write, base

ns, b = base("smith-machine-squat")
start, end = ns["start"], ns["end"]
write("barbell-back-squat", start, end, [], b["load"], tempo=2.8, yaw=32)
