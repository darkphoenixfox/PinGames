"""Redline Zero (D-652): makes the lands' ground textures tile.

    python scripts/tools/prepare_shmup_ground.py

assets/source/shmup/gen/g_<land>.png (Qwen-Image pictures of ground seen
from straight above) -> assets/textures/shmup/ground/<land>.png, 1024 px.
A picture does not tile by itself: it is blended with itself rolled half
way round both ways, the rolled copy taking over towards the edges, so each
edge shows the picture's middle and meets the opposite edge without a seam.
"""
import os

import numpy as np
from PIL import Image

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
SRC = os.path.join(ROOT, "assets", "source", "shmup", "gen")
OUT = os.path.join(ROOT, "assets", "textures", "shmup", "ground")
SIZE = 1024
LANDS = ["desert", "jungle", "forest", "city", "snow", "metro"]

os.makedirs(OUT, exist_ok=True)
for land in LANDS:
    src = os.path.join(SRC, "g_%s.png" % land)
    if not os.path.exists(src):
        print("missing", src)
        continue
    a = np.asarray(Image.open(src).convert("RGB").resize((SIZE, SIZE), Image.LANCZOS), dtype=np.float32)
    b = np.roll(a, (SIZE // 2, SIZE // 2), axis=(0, 1))
    t = np.linspace(0.0, 1.0, SIZE, dtype=np.float32)
    ramp = np.clip(np.minimum(t, 1.0 - t) * 2.0 / 0.55, 0.0, 1.0)   # 0 at the edges, 1 over the middle
    ramp = ramp * ramp * (3.0 - 2.0 * ramp)
    m = np.minimum.outer(ramp, ramp)[..., None]
    out = a * m + b * (1.0 - m)
    Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).save(os.path.join(OUT, land + ".png"), optimize=True)
    print(land, "ok")
