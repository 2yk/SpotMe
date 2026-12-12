"""Wrist curl: kneeling at a flat bench, forearms along its top, hands over the far edge holding dumbbells. The
hands drop below the edge and curl up above it. The figure has no wrist joint, so the forearm tips a little with
the hands. Also builds reverse-wrist-curl (palms down: grip direction can't be drawn)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write

BENCH_Y = 136
ELBOW = [98, BENCH_Y - 8, 12]


def pose(ang):
    sh = P(ELBOW, -108, L["upper"], 3)
    pelvis = P([sh[0], sh[1], 0], 118, L["torso"])
    p = trunk(pelvis, -62, head_ang=-66)
    p["kneeL"] = [0, 0, 9]
    hip = p["hipL"]
    knee_dx = (L["thigh"] ** 2 - (177 - hip[1]) ** 2) ** 0.5
    p["kneeL"] = [hip[0] + knee_dx, 177, 9]
    p["ankleL"] = P(p["kneeL"], 180, L["shin"])
    p["toeL"] = P(p["ankleL"], 165, L["foot"])
    p["elbowL"] = [ELBOW[0], ELBOW[1], 13]
    p["handL"] = P(p["elbowL"], ang, L["fore"], -2)
    return mirror(p)


def build(fid, low, high):
    start, end = pose(low), pose(high)
    for k in end:
        if not k.startswith("hand"):
            end[k] = start[k]
    props = [slab([[82, BENCH_Y], [114, BENCH_Y]], -22, 22, 7)]
    for x in (86, 110):
        for z in (-19, 19):
            props.append(line([[x, BENCH_Y + 3, z], [x, 181, z]], 5))
    write(fid, start, end, props, {"type": "dumbbells", "axis": [0, 0, 1]}, tempo=2.2, yaw=25)


build("wrist-curl", 24, -26)
if __name__ == "__main__":
    pass
