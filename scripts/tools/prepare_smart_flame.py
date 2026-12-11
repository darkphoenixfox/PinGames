"""Redline Zero (D-885): the Smart gun's shot, a round green flame.

The director's picture (scripts/tools/ref/smart_flame_reference.webp) is a
ball of green fire on a dark green ground. For a shot drawn with additive
blending (games/shmup/shaders/flame_shot.gdshader) the ground must be black:
its level is taken away and the picture is faded to black towards a circle,
so it is round and nothing square is left. Colour only, no alpha.

    python scripts/tools/prepare_smart_flame.py

Writes assets/textures/shmup/smart_flame.png (256 x 256).
"""
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "scripts/tools/ref/smart_flame_reference.webp"
OUT = ROOT / "assets/textures/shmup/smart_flame.png"
GROUND = np.array([10.0, 30.0, 28.0])   # the picture's dark green ground (its brightest)
SIZE = 256


def main() -> None:
    img = Image.open(SRC).convert("RGB")
    w, h = img.size
    a = np.asarray(img, dtype=np.float32)
    a = np.clip((a - GROUND) / (255.0 - GROUND), 0.0, 1.0)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    r = np.hypot(xx / w - 0.505, yy / h - 0.5)          # the ball's middle, as a share of the width
    t = np.clip((0.47 - r) / (0.47 - 0.36), 0.0, 1.0)  # full inside 0.36, black by 0.47
    mask = t * t * (3.0 - 2.0 * t)
    out = np.clip(a * mask[..., None] * 1.25, 0.0, 1.0)
    Image.fromarray((out * 255.0 + 0.5).astype(np.uint8), "RGB").resize((SIZE, SIZE), Image.LANCZOS).save(OUT)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
