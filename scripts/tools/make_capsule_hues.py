"""Redline Zero (D-715): the pick-up capsule's texture in each pick-up's colour.

The director's capsule (assets/models/shmup/item_capsule.glb) is blue. Its
texture is read out of the model, and its hue turned for each kind; grey
metal has no hue to turn and stays as it is.

    python scripts/tools/make_capsule_hues.py

Writes assets/textures/shmup/capsule_<kind>.png. Run again after
prepare_shmup_jets.py has made the capsule again.
"""
import io
import json
import struct
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets/models/shmup/item_capsule.glb"
OUT = ROOT / "assets/textures/shmup"
BLUE = 0.6          # the capsule's own hue (0..1)
# kind: (hue, saturation x, value x)
HUES = {
    "h": (0.07, 1.1, 1.05),   # homing missiles: orange
    "k": (0.78, 1.0, 1.0),    # drones: purple
    "b": (0.0, 1.2, 0.95),    # bomb: red
    "s": (0.53, 0.5, 1.25),   # D-884: shield: light blue (a pale, bright blue)
}


def texture() -> Image.Image:
    data = SRC.read_bytes()
    json_len = struct.unpack("<I", data[12:16])[0]
    doc = json.loads(data[20:20 + json_len])
    blob = data[20 + json_len + 8:]
    view = doc["bufferViews"][doc["images"][0]["bufferView"]]
    start = view.get("byteOffset", 0)
    return Image.open(io.BytesIO(blob[start:start + view["byteLength"]])).convert("RGB")


def main() -> None:
    hsv = np.asarray(texture().convert("HSV"), dtype=np.float32) / 255.0
    for kind, (hue, sat, val) in HUES.items():
        out = hsv.copy()
        out[..., 0] = (out[..., 0] + hue - BLUE) % 1.0
        out[..., 1] = np.clip(out[..., 1] * sat, 0.0, 1.0)
        out[..., 2] = np.clip(out[..., 2] * val, 0.0, 1.0)
        img = Image.fromarray((out * 255.0 + 0.5).astype(np.uint8), "HSV").convert("RGB")
        img.save(OUT / f"capsule_{kind}.png")
        print("wrote", OUT / f"capsule_{kind}.png", img.size)


if __name__ == "__main__":
    main()
