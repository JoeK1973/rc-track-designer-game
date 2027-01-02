"""The 1:12 Mini's second body, the Hatch: a small, upright hatchback racer of our own, the right size.
(mad_mini_max.py makes its first.)

    python tools/mini/stand_in.py      (needs numpy and Pillow; run from the project)

Writes assets/models/mini_hatch_car.glb and assets/textures/livery/mini_hatch_<colour>.jpg. It shares its
making with tools/gt12/stand_in.py and tools/lmp12/stand_in.py. The Wheel nodes must match
CarSetup.derive().mini.
"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
sys.path.insert(0, str(HERE / "lmp12"))
import stand_in as base
del sys.modules["stand_in"]
sys.path.insert(0, str(HERE / "gt12"))
import importlib.util

spec = importlib.util.spec_from_file_location("gt", HERE / "gt12" / "stand_in.py")
gt = importlib.util.module_from_spec(spec)
sys.modules["stand_in"] = base
spec.loader.exec_module(gt)

FRONT, REAR = 0.0945, -0.0805          # axles: 175 mm
WHEEL_F, WHEEL_R = 0.023, 0.024        # 46 and 48 mm (the game draws them smaller: MODELLED in car_visual.gd)
WIDE = 0.024
# 162 mm wide, a short nose and tail, and a tall cabin that runs right to the back.
SHAPE = {"nose": 0.153, "tail": -0.133, "screen": (0.062, 0.026), "back": (-0.098, -0.131), "roof": 0.101, "bonnet": 0.062, "deck": 0.066, "wing": 0.108, "cab": 0.060, "arch": 0.0085, "engine": "front", "across": 0.172}

if __name__ == "__main__":
    for mod in (base, gt):
        mod.FRONT, mod.REAR, mod.WHEEL = FRONT, REAR, WHEEL_R
    gt.HALF = 0.081
    body, floor = gt.body(SHAPE), base.floor()
    back = base.wheel(WIDE)
    base.WHEEL = WHEEL_F
    front = base.wheel(WIDE)
    zf, zr = 0.080 - WIDE / 2, 0.0805 - WIDE / 2
    base.save(base.ROOT / "assets/models/mini_hatch_car.glb", {"Body": body, "Floor": floor, "Wheel": front, "WheelRear": back},
              {"WheelFR": (FRONT, WHEEL_F, zf), "WheelFL": (FRONT, WHEEL_F, -zf), "WheelRR": (REAR, WHEEL_R, zr), "WheelRL": (REAR, WHEEL_R, -zr)})
    for colour in gt.COLOURS:
        base.paint(*colour, car="mini_hatch")
