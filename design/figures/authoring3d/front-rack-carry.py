"""Front rack carry: walking with one kettlebell racked at the near shoulder, elbow down and tight; the other arm
free."""
import os, sys, importlib.util
here = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, here)
from rig import L, P, write
spec = importlib.util.spec_from_file_location("fc", os.path.join(here, "farmers-carry.py"))
fc = importlib.util.module_from_spec(spec); spec.loader.exec_module(fc)


def arms(p):
    p["elbowL"] = P(p["shoulderL"], 68, L["upper"], -2)
    p["handL"] = P(p["elbowL"], -68, L["fore"], -12)
    fc.hang(p, "R", -1)


start, end = fc.walk(arms)
load = {"type": "held", "kind": "kettlebell", "at": "handL", "offset": [4, -3, 2], "axis": [0, 0, 1]}
write("front-rack-carry", start, end, [], load, tempo=1.4, yaw=20)
