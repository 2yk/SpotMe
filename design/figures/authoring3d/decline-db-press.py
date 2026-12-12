"""Decline DB press: the decline barbell bench with a dumbbell in each hand."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import base, write

_, b = base("decline-barbell-bench-press")
write("decline-db-press", b["start"], b["end"], b["props"], {"type": "dumbbells", "axis": [0, 0, 1]},
      tempo=2.6, yaw=-25)
