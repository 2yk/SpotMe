"""Reverse wrist curl: as wrist-curl with the palms down (which can't be drawn); a smaller, lighter lift."""
import os, importlib.util
here = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("wc", os.path.join(here, "wrist-curl.py"))
wc = importlib.util.module_from_spec(spec); spec.loader.exec_module(wc)
wc.build("reverse-wrist-curl", 14, -28)
