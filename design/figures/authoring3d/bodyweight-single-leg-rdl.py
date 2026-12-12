"""Bodyweight single-leg RDL: single-leg-rdl with no load."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import write, base

_, b = base("single-leg-rdl")
write("bodyweight-single-leg-rdl", b["start"], b["end"], [], None, tempo=3.2, yaw=20)
