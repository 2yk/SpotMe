"""Barbell shrug: as db-shrug, with a barbell held in front of the thighs."""
import os, sys, importlib.util
here = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("shrug", os.path.join(here, "db-shrug.py"))
shrug = importlib.util.module_from_spec(spec); spec.loader.exec_module(shrug)
shrug.build("barbell-shrug", {"type": "bar", "length": 96, "plate": 15}, hand_dx=17, hand_z=13, yaw=20)
