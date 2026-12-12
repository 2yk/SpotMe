"""Overhead carry: walking with one dumbbell locked out overhead on the near side; the other arm free."""
import os, sys, importlib.util
here = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, here)
from rig import L, P, write
spec = importlib.util.spec_from_file_location("fc", os.path.join(here, "farmers-carry.py"))
fc = importlib.util.module_from_spec(spec); spec.loader.exec_module(fc)


def arms(p):
    p["elbowL"] = P(p["shoulderL"], -74, L["upper"], 6)
    p["handL"] = P(p["elbowL"], -82, L["fore"], -4)
    fc.hang(p, "R", -1)


start, end = fc.walk(arms)
write("overhead-carry", start, end, [], fc.dumbbell("handL"), tempo=1.4, yaw=38)
