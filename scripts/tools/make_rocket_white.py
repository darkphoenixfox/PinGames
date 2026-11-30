"""Redline Zero (D-717): the rocket's texture in white, for the jet's own
homing missiles (the boss's rockets keep the model's colours).

    python scripts/tools/make_rocket_white.py

Reads the texture out of assets/models/shmup/boss_rocket.glb and writes
assets/textures/shmup/rocket_white.png: its light and shade kept, its colour
taken out, lifted towards white.
"""
import io
import json
import struct
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets/models/shmup/boss_rocket.glb"
OUT = ROOT / "assets/textures/shmup/rocket_white.png"
FLOOR = 0.5   # the darkest it gets

data = SRC.read_bytes()
json_len = struct.unpack("<I", data[12:16])[0]
doc = json.loads(data[20:20 + json_len])
blob = data[20 + json_len + 8:]
view = doc["bufferViews"][doc["images"][0]["bufferView"]]
start = view.get("byteOffset", 0)
grey = np.asarray(Image.open(io.BytesIO(blob[start:start + view["byteLength"]])).convert("L"), dtype=np.float32) / 255.0
grey = (grey - grey.min()) / max(1e-6, grey.max() - grey.min())
white = FLOOR + (1.0 - FLOOR) * grey
Image.fromarray((np.stack([white, white, white * 1.0], axis=-1) * 255.0 + 0.5).astype(np.uint8), "RGB").save(OUT)
print("wrote", OUT)
