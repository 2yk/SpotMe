"""Cable hip adduction: side-on to the pulley, the strapped leg starts out toward it and sweeps across in front of
the standing one."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import base

ns, _ = base("cable-hip-abduction")
ns["build"].__globals__["write"] = __import__("rig").write
ns["build"]("cable-hip-adduction", 126, 76, 40, "L")
