"""Smith machine shrug: the barbell shrug with the bar running on two upright rails."""
import os, sys, importlib.util
here = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, here)
from rig import line
spec = importlib.util.spec_from_file_location("shrug", os.path.join(here, "db-shrug.py"))
shrug = importlib.util.module_from_spec(spec); spec.loader.exec_module(shrug)
rails = []
for x in (43, 157):
    rails.append(line([[x, 181, 13], [x, 20, 13]], 5))
    rails.append(line([[x, 181, -6], [x, 181, 30]], 5))
rails.append(line([[43, 20, 13], [157, 20, 13]], 5))
shrug.build("smith-machine-shrug", {"type": "bar", "length": 110, "plate": 14}, hand_dx=17, hand_z=13,
            props=rails, yaw=20)
