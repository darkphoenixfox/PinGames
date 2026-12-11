"""Redline Zero (D-884): the green gun's sphere.

The director's power-up sphere (assets/models/shmup/powerup.glb) is red. Its
colour texture is read out of the model and its hue turned to green; the grey
metal has no hue to turn and stays as it is.

    python scripts/tools/make_sphere_hues.py

Writes assets/textures/shmup/sphere_g.png.
"""
import io
import json
import struct
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets/models/shmup/powerup.glb"
OUT = ROOT / "assets/textures/shmup/sphere_g.png"
GREEN = 0.33            # the target hue (0..1); the sphere's own is red, 0.0


def texture() -> Image.Image:
    data = SRC.read_bytes()
    json_len = struct.unpack("<I", data[12:16])[0]
    doc = json.loads(data[20:20 + json_len])
    blob = data[20 + json_len + 8:]
    tex = doc["materials"][0]["pbrMetallicRoughness"]["baseColorTexture"]["index"]
    image = doc["textures"][tex]["source"]
    view = doc["bufferViews"][doc["images"][image]["bufferView"]]
    start = view.get("byteOffset", 0)
    return Image.open(io.BytesIO(blob[start:start + view["byteLength"]])).convert("RGB")


def main() -> None:
    hsv = np.asarray(texture().convert("HSV"), dtype=np.float32) / 255.0
    hsv[..., 0] = (hsv[..., 0] + GREEN) % 1.0
    hsv[..., 1] = np.clip(hsv[..., 1] * 0.95, 0.0, 1.0)
    img = Image.fromarray((hsv * 255.0 + 0.5).astype(np.uint8), "HSV").convert("RGB")
    img.save(OUT)
    print("wrote", OUT, img.size)


if __name__ == "__main__":
    main()
