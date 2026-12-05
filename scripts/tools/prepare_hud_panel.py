"""Redline Zero: cuts the director's HUD panel picture into its icons (D-778).

    python scripts/tools/prepare_hud_panel.py

In:  scripts/tools/ref/hud_panel_reference.png (1920 x 558: the panel on the sea)
Out: assets/textures/shmup/hud/cell_full.png   a shield cell, full
     assets/textures/shmup/hud/cell_low.png    the same, its light turned red
     assets/textures/shmup/hud/cell_empty.png  the same, empty
     assets/textures/shmup/hud/gun_on.png      a lit step of the gun's level (the flames)
     assets/textures/shmup/hud/gun_off.png     a dark one
     assets/textures/shmup/hud/bomb_on.png     a bomb
     assets/textures/shmup/hud/bomb_off.png    its outline
The panel itself (ground, grid, edge) is drawn by the game.
"""
import colorsys
from collections import deque
from PIL import Image, ImageFilter

SRC = "scripts/tools/ref/hud_panel_reference.png"
OUT = "assets/textures/shmup/hud/"
DARK = 92   # nothing of the panel's ground or grid is brighter than this

src = Image.open(SRC).convert("RGB")


def cut(box):
    """The picture in `box`, the panel's ground round it made see-through:
    whatever dark can be reached from the box's edge. Cropped to what is left."""
    im = src.crop(box)
    w, h = im.size
    px = im.load()
    out = [[False] * w for _ in range(h)]
    todo = deque()
    for x in range(w):
        todo.append((x, 0)); todo.append((x, h - 1))
    for y in range(h):
        todo.append((0, y)); todo.append((w - 1, y))
    while todo:
        x, y = todo.popleft()
        if x < 0 or y < 0 or x >= w or y >= h or out[y][x] or max(px[x, y]) >= DARK:
            continue
        out[y][x] = True
        todo.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))
    mask = Image.new("L", (w, h))
    mask.putdata([0 if out[y][x] else 255 for y in range(h) for x in range(w)])
    bb = mask.getbbox()
    soft = mask.filter(ImageFilter.GaussianBlur(0.8)).point(lambda v: 0 if v < 110 else min(255, (v - 110) * 2))
    res = im.convert("RGBA")
    res.putalpha(soft)
    return res.crop(bb), mask.crop(bb)


# The shield's cells: the first is full, the third is empty in its right half.
full, _ = cut((105, 125, 372, 300))
third, _ = cut((622, 125, 890, 300))
third = third.resize(full.size, Image.LANCZOS)
w, h = full.size
half = third.crop((w // 2 + 6, 0, w, h))
empty = Image.new("RGBA", (w, h))
empty.paste(half, (w - half.width, 0))
empty.paste(half.transpose(Image.FLIP_LEFT_RIGHT), (0, 0))
strip = half.crop((0, 0, 1, h))
for x in range(half.width, w - half.width):
    empty.paste(strip, (x, 0))
# Its dark glass: the ground's dark reaches it through the frame's gaps.
glass = Image.new("RGBA", (w, h))
glass.paste((36, 40, 60, 255), (12, 12, w - 12, h - 12))
empty = Image.alpha_composite(glass, empty)
full.save(OUT + "cell_full.png")
empty.save(OUT + "cell_empty.png")
# Low: the light inside turned from cyan to red.
low = full.copy()
lp = low.load()
for y in range(int(h * 0.12), int(h * 0.88)):
    for x in range(int(w * 0.07), int(w * 0.93)):
        r, g, b, a = lp[x, y]
        hh, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
        if s > 0.3 and 0.42 < hh < 0.68:
            r2, g2, b2 = colorsys.hsv_to_rgb(0.0, min(1.0, s * 1.15), v)
            lp[x, y] = (int(r2 * 255), int(g2 * 255), int(b2 * 255), a)
low.save(OUT + "cell_low.png")

# The gun's level: plain rectangles, cut as they are.
src.crop((1035, 208, 1095, 282)).convert("RGBA").save(OUT + "gun_on.png")
src.crop((1262, 155, 1322, 282)).convert("RGBA").save(OUT + "gun_off.png")

# The bomb, and its outline for one that is not there.
bomb, solid = cut((128, 296, 250, 496))
bomb.save(OUT + "bomb_on.png")
inner = solid.filter(ImageFilter.MinFilter(9))
edge = Image.eval(Image.merge("L", [solid]), lambda v: v)
edge.paste(0, (0, 0), inner)
off = Image.new("RGBA", bomb.size, (86, 70, 70, 0))
off.putalpha(edge.filter(ImageFilter.GaussianBlur(0.7)).point(lambda v: int(v * 0.85)))
off.save(OUT + "bomb_off.png")
for n in ("cell_full", "cell_low", "cell_empty", "gun_on", "gun_off", "bomb_on", "bomb_off"):
    print(n, Image.open(OUT + n + ".png").size)

# The panel's frame (the director asked for the metal one used before, D-621):
# the shield plate's closed left end and its mirror image, its glass half see-through.
plate = Image.open(OUT + "stock_plate.png").convert("RGBA")
left = plate.crop((0, 0, 290, plate.height))
frame = Image.new("RGBA", (580, plate.height))
frame.paste(left, (0, 0))
frame.paste(left.transpose(Image.FLIP_LEFT_RIGHT), (290, 0))
fp = frame.load()
seen = set()
todo = deque([(290, frame.height // 2)])
while todo:
    x, y = todo.popleft()
    if (x, y) in seen or not (0 <= x < frame.width and 0 <= y < frame.height):
        continue
    r, g, b, a = fp[x, y]
    if a < 200 or max(r, g, b) > 62:   # the glass is dark; its rim and the lit lines are not
        continue
    seen.add((x, y))
    fp[x, y] = (r, g, b, 128)
    todo.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))
frame.save(OUT + "panel_frame.png")
print("panel_frame", frame.size, "glass", min(p[0] for p in seen), min(p[1] for p in seen), max(p[0] for p in seen), max(p[1] for p in seen))
