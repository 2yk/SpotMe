"""Rowing machine: from the catch (knees bent, arms reaching to the flywheel) to the finish (legs long, torso
leaning back, the handle at the ribs); the seat slides back along the rail."""
import os, sys, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rig import L, P, along, joint, trunk, mirror, slab, line, write

SEAT_Y = 156
ANKLE = [146, 156, 9]
FLY = [172, 150]


def pose(px, lean, hand):
    p = trunk([px, SEAT_Y - 7, 0], lean, head_ang=lean if lean < -90 else -84)
    p["ankleL"] = list(ANKLE)
    p["toeL"] = P(ANKLE, -62, L["foot"])
    p["kneeL"] = joint(p["hipL"], p["ankleL"], L["thigh"], L["shin"], [0, -1, 0])
    p["handL"] = [hand[0], hand[1], 8]
    p["elbowL"] = joint(p["shoulderL"], p["handL"], L["upper"], L["fore"], [-1, 0.5, 0.5])
    return mirror(p)


start = pose(105, -66, [148, 118])
end = pose(77, -108, [88, 125])
for k in ("ankleL", "ankleR", "toeL", "toeR"):
    end[k] = start[k]
props = [line([[40, SEAT_Y + 9, 0], [160, SEAT_Y + 9, 0]], 6),                     # rail
         line([[46, SEAT_Y + 9, 0], [46, 181, 0]], 6),
         {"line": [[FLY[0] + 17 * math.cos(math.radians(d)), FLY[1] + 17 * math.sin(math.radians(d)), 0]
                   for d in range(0, 361, 20)], "w": 5},                           # flywheel
         line([[FLY[0], FLY[1] + 17, 0], [FLY[0], 181, 0]], 6),
         slab([[145, 150], [153, 166]], -20, 20, 5),                               # foot plates
         line([[160, SEAT_Y + 9, 0], [FLY[0], FLY[1], 0]], 5)]
anchor = [FLY[0], 122, 0]
props.append(line([[anchor[0], anchor[1], 0], [FLY[0], FLY[1] - 17, 0]], 4))
load = [{"type": "cable", "handle": "bar", "anchor": anchor},
        {"type": "platform", "at": "pelvis", "offset": [0, 9, 0], "angle": 0, "length": 18, "width": 20}]
write("rowing-machine", start, end, props, load, tempo=2.2)
