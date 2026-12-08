# Tilt Breaker 2P: sprites for each player's energy bar on the TABLE (D-837).
#   python scripts/tools/gen_tb_energy_bar.py
# Out (assets/textures/breakout/hud/):
#   energy_frame.png  the casing, a nine-slice (margins 18 px): gunmetal bevel,
#                     rivets, a dark glass recess with faint scanlines
#   energy_cell.png   one cell of charge, white to grey: the game tints it
#   energy_badge.png  the player's round badge, white rim: the game tints it
# Drawn at twice the size they are shown, so they stay smooth when scaled.
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "textures", "breakout", "hud")
os.makedirs(OUT, exist_ok=True)


def vgrad(w, h, stops):
    """A vertical gradient through (t, (r, g, b, a)) stops."""
    a = np.zeros((h, w, 4), np.float32)
    ts = [s[0] for s in stops]
    for y in range(h):
        t = y / max(1, h - 1)
        for i in range(len(stops) - 1):
            if ts[i] <= t <= ts[i + 1]:
                k = (t - ts[i]) / max(1e-6, ts[i + 1] - ts[i])
                a[y, :] = np.array(stops[i][1]) * (1 - k) + np.array(stops[i + 1][1]) * k
                break
    return Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA")


def rounded_mask(w, h, r, inset=0):
    m = Image.new("L", (w, h), 0)
    ImageDraw.Draw(m).rounded_rectangle((inset, inset, w - 1 - inset, h - 1 - inset), r, fill=255)
    return m


def paste_masked(base, img, mask):
    base.alpha_composite(Image.composite(img, Image.new("RGBA", img.size, (0, 0, 0, 0)), mask))


# --- The casing: 96 x 64, nine-slice margins 18.
W, H, R = 96, 64, 14
frame = Image.new("RGBA", (W, H), (0, 0, 0, 0))
# Drop shadow.
sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
ImageDraw.Draw(sh).rounded_rectangle((2, 4, W - 3, H - 1), R, fill=(0, 0, 0, 150))
frame.alpha_composite(sh.filter(ImageFilter.GaussianBlur(2)))
# Outer metal: light at the top, dark at the bottom.
metal = vgrad(W, H, [(0, (190, 200, 215, 255)), (0.18, (120, 130, 148, 255)), (0.55, (62, 68, 82, 255)), (1, (30, 33, 42, 255))])
paste_masked(frame, metal, rounded_mask(W, H - 2, R, 0).resize((W, H)))
# A bright rim line along the top, a dark one inside the bevel.
d = ImageDraw.Draw(frame)
d.rounded_rectangle((1, 1, W - 2, H - 3), R - 1, outline=(225, 235, 250, 170), width=1)
d.rounded_rectangle((5, 5, W - 6, H - 7), R - 5, outline=(18, 20, 26, 255), width=2)
# The glass recess: deep navy, lighter towards the top, faint scanlines.
gw, gh = W - 16, H - 18
glass = vgrad(gw, gh, [(0, (26, 40, 62, 255)), (0.5, (10, 16, 28, 255)), (1, (6, 9, 16, 255))])
ga = np.array(glass)
ga[1::3, :, :3] = (ga[1::3, :, :3] * 0.78).astype(np.uint8)
glass = Image.fromarray(ga, "RGBA")
gmask = rounded_mask(gw, gh, R - 7)
frame.alpha_composite(Image.composite(glass, Image.new("RGBA", glass.size, (0, 0, 0, 0)), gmask), (8, 7))
# Inner shadow under the bevel's top edge.
d.line((12, 8, W - 13, 8), fill=(0, 0, 0, 160), width=2)
# A rivet on each end cap.
for cx in (6, W - 7):
    cy = (H - 2) // 2
    d.ellipse((cx - 2, cy - 2, cx + 2, cy + 2), fill=(40, 44, 54, 255))
    d.ellipse((cx - 2, cy - 2, cx + 1, cy + 1), fill=(200, 210, 225, 255))
frame.save(os.path.join(OUT, "energy_frame.png"))

# --- One cell: 24 x 40, a glossy rounded bar (white to grey; tinted in the game).
CW, CH = 24, 40
cell = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
body = vgrad(CW, CH, [(0, (255, 255, 255, 255)), (0.45, (215, 215, 215, 255)), (0.55, (165, 165, 165, 255)), (1, (120, 120, 120, 255))])
paste_masked(cell, body, rounded_mask(CW, CH, 5, 1))
dc = ImageDraw.Draw(cell)
dc.rounded_rectangle((4, 3, CW - 5, 12), 3, fill=(255, 255, 255, 200))   # the gloss
dc.rounded_rectangle((1, 1, CW - 2, CH - 2), 5, outline=(90, 90, 90, 255), width=1)
cell.save(os.path.join(OUT, "energy_cell.png"))

# --- The badge: 64 x 64, a disc with a bevelled rim (tinted in the game).
B = 64
badge = Image.new("RGBA", (B, B), (0, 0, 0, 0))
sh = Image.new("RGBA", (B, B), (0, 0, 0, 0))
ImageDraw.Draw(sh).ellipse((3, 5, B - 3, B - 1), fill=(0, 0, 0, 150))
badge.alpha_composite(sh.filter(ImageFilter.GaussianBlur(2)))
rim = vgrad(B, B, [(0, (255, 255, 255, 255)), (0.5, (190, 190, 190, 255)), (1, (110, 110, 110, 255))])
m = Image.new("L", (B, B), 0)
ImageDraw.Draw(m).ellipse((2, 2, B - 3, B - 3), fill=255)
paste_masked(badge, rim, m)
inner = vgrad(B, B, [(0, (40, 40, 40, 255)), (1, (90, 90, 90, 255))])
m2 = Image.new("L", (B, B), 0)
ImageDraw.Draw(m2).ellipse((8, 8, B - 9, B - 9), fill=255)
paste_masked(badge, inner, m2)
ImageDraw.Draw(badge).arc((10, 10, B - 11, B - 11), 200, 340, fill=(255, 255, 255, 120), width=2)
badge.save(os.path.join(OUT, "energy_badge.png"))
print("written to", os.path.normpath(OUT))
