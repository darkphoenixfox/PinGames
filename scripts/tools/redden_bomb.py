# Redline Zero (D-688): turns the bomb's blue to red in its pictures: the
# HUD's bomb pips, the canister on the HUD's bomb panel (the panel's frame is
# left as it is) and the bomb model's textures. Run it once on the blue
# originals; run on red ones it does nothing (nothing blue is left).
#   python scripts/tools/redden_bomb.py
import os

import numpy as np
from PIL import Image

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
# file, and how far across the picture the change reaches (a share of its width)
JOBS = [
    ("assets/textures/shmup/hud/bomb_pip_on.png", 1.0),
    ("assets/textures/shmup/hud/bomb_pip_off.png", 1.0),
    ("assets/textures/shmup/hud/bomb_panel.png", 0.36),
    ("assets/models/shmup/energy_bomb_energy_bomb_Image_0.png", 1.0),
    ("assets/models/shmup/energy_bomb_energy_bomb_Image_1.png", 1.0),
    ("assets/models/shmup/energy_bomb_energy_bomb_Image_2.png", 1.0),
]

for name, reach in JOBS:
    path = os.path.join(ROOT, name)
    im = Image.open(path)
    mode = im.mode
    a = np.array(im.convert("RGBA")).astype(float)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    hi = np.maximum(r, np.maximum(g, b))
    lo = np.minimum(r, np.minimum(g, b))
    # How blue a pixel is: 0 where red is as strong as blue, 1 where blue leads by 55 or more.
    w = np.clip((b - r - 15.0) / 40.0, 0.0, 1.0)
    w[:, int(a.shape[1] * reach):] = 0.0
    red = np.stack([hi, lo * 0.3, lo * 0.25], axis=-1)   # a deep red: a light blue must not come out pink
    a[..., :3] = a[..., :3] * (1.0 - w[..., None]) + red * w[..., None]
    Image.fromarray(a.astype("uint8"), "RGBA").convert(mode).save(path)
    print("%s: %d pixels" % (name, int((w > 0).sum())))
