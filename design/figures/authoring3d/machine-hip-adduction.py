"""Hip adductor machine: the abductor machine the other way round. The pads sit inside the knees; the legs start
wide and squeeze together."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib.util

spec = importlib.util.spec_from_file_location("abd", os.path.join(os.path.dirname(os.path.abspath(__file__)),
                                                                 "machine-hip-abduction.py"))
abd = importlib.util.module_from_spec(spec)
spec.loader.exec_module(abd)
abd.build("machine-hip-adduction", 52, 8, True)
