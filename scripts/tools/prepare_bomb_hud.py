"""Redline Zero: cuts the director's bomb-count picture into the HUD's parts (D-618, D-620).

    python scripts/tools/prepare_bomb_hud.py

In:  scripts/tools/ref/bomb_hud_reference.png (1024 x 1024, on black; D-620's picture)
Out: assets/textures/shmup/hud/bomb_panel.png    the frame and the bomb, its pips painted out
     assets/textures/shmup/hud/bomb_pip_on.png   a lit pip
     assets/textures/shmup/hud/bomb_pip_off.png  a dark pip
The picture has four pips; the game draws its own five on the empty plate.
"""
import os
from PIL import Image, ImageDraw

SRC = "scripts/tools/ref/bomb_hud_reference.png"
OUT = "assets/textures/shmup/hud/"
BOX = (43, 319, 974, 707)         # everything that is not black
PIPS = (408, 432, 896, 613)       # the plate the pips are on
LEFT = (382, 396)                 # columns of clean plate left of them
RIGHT = (897, 903)                # and right of them
PIP_ON = (538, 428, 644, 616)     # the second pip (lit), with its glow
PIP_OFF = (792, 428, 898, 616)    # the fourth (dark)

src = Image.open(SRC).convert("RGB")
px = src.load()


def mean(x0, x1, y):
    return tuple(sum(px[x, y][c] for x in range(x0, x1)) / (x1 - x0) for c in range(3))


def plate(y, x):
    """The plate's own colour at (x, y): between the clean plate at its two ends."""
    ca, cb = mean(LEFT[0], LEFT[1], y), mean(RIGHT[0], RIGHT[1], y)
    k = max(0.0, min(1.0, (x - LEFT[1]) / (RIGHT[0] - LEFT[1])))
    return tuple(int(ca[c] + (cb[c] - ca[c]) * k) for c in range(3))


def pip(box, lo, span, gain):
    out = Image.new("RGBA", (box[2] - box[0], box[3] - box[1]))
    o = out.load()
    for y in range(box[1], box[3]):
        for x in range(box[0], box[2]):
            bg = plate(y, x)
            p = px[x, y]
            d = max(abs(p[c] - bg[c]) for c in range(3))
            a = max(0.0, min(1.0, (d - lo) / span)) * gain
            o[x - box[0], y - box[1]] = (p[0], p[1], p[2], int(a * 255))
    return out


os.makedirs(OUT, exist_ok=True)
pip(PIP_ON, 6, 50, 1.0).save(OUT + "bomb_pip_on.png")
pip(PIP_OFF, 9, 14, 0.9).save(OUT + "bomb_pip_off.png")

# The panel: the pips painted over with the plate's own colour, row by row.
panel = src.copy()
q = panel.load()
for y in range(PIPS[1], PIPS[3]):
    for x in range(PIPS[0], PIPS[2]):
        q[x, y] = plate(y, x)

# What is black round it becomes see-through (its glow fades out).
dark = Image.new("L", src.size)
dp = dark.load()
for y in range(src.size[1]):
    for x in range(src.size[0]):
        dp[x, y] = 255 if max(px[x, y]) < 46 else 0
# (The plates are as dark as the glow in places: they are kept solid by hand.)
solid = ImageDraw.Draw(dark)
solid.rectangle((98, 418, 332, 622), fill=0)
solid.polygon([(372, 410), (896, 410), (930, 446), (930, 598), (896, 630), (372, 630)], fill=0)
ImageDraw.floodfill(dark, (0, 0), 128)
out = Image.new("RGBA", src.size)
o = out.load()
for y in range(BOX[1], BOX[3]):
    for x in range(BOX[0], BOX[2]):
        p = q[x, y]
        if dp[x, y] == 128:
            a = max(0.0, min(1.0, (max(p) - 6) / 40.0))
            k = 1.0 / max(a, 0.2)
            o[x, y] = (min(255, int(p[0] * k)), min(255, int(p[1] * k)), min(255, int(p[2] * k)), int(a * 255))
        else:
            o[x, y] = (p[0], p[1], p[2], 255)
out.crop(BOX).save(OUT + "bomb_panel.png")
print("ok", out.crop(BOX).size)

# D-621: the shield's bar is the same plate without the bomb's frame, turned
# round (its open end is under the shield's icon).
out.crop(BOX).crop((335, 0, BOX[2] - BOX[0], BOX[3] - BOX[1])).transpose(Image.FLIP_LEFT_RIGHT).save(OUT + "stock_plate.png")
# D-623: an empty frame for the shield's icon, made from the one clean corner
# of the bomb's frame (top left; the bomb covers the rest), mirrored both ways.
# What is inside it is plain dark plate: the icon goes there.
pan = out.crop(BOX)
QX, QY, QW, QH = 1, 41, 168, 160          # the corner, in the panel's pixels
quad = pan.crop((QX, QY, QX + QW, QY + QH))
qp = quad.load()
for y in range(QH):
    for x in range(QW):
        ax, ay = x + QX + BOX[0], y + QY + BOX[1]     # in the picture
        if ax > 184 and ay < 414:                      # the bomb's fin is over the top bar here
            qp[x, y] = qp[184 - QX - BOX[0], y]
        elif ax > 100 and ay > 412 and (ax - 100) + (ay - 412) > 33:
            qp[x, y] = (20, 30, 38, 255)
frame = Image.new("RGBA", (QW * 2, QH * 2))
frame.paste(quad, (0, 0))
frame.paste(quad.transpose(Image.FLIP_LEFT_RIGHT), (QW, 0))
frame.paste(frame.crop((0, 0, QW * 2, QH)).transpose(Image.FLIP_TOP_BOTTOM), (0, QH))
frame.save(OUT + "icon_frame.png")

# The shield's icon: the director's picture of the S sphere, cut out of its black ground.
ball = Image.open("scripts/tools/ref/shield_icon_reference.png").convert("RGB")
bp = ball.load()
dark = Image.new("L", ball.size)
dp = dark.load()
for y in range(ball.size[1]):
    for x in range(ball.size[0]):
        dp[x, y] = 255 if max(bp[x, y]) < 60 else 0
ImageDraw.Draw(dark).ellipse((230, 220, 800, 800), fill=0)   # (its own dark lines stay solid)
ImageDraw.floodfill(dark, (0, 0), 128)
cut = Image.new("RGBA", ball.size)
o = cut.load()
for y in range(ball.size[1]):
    for x in range(ball.size[0]):
        p = bp[x, y]
        if dp[x, y] == 128:
            a = max(0.0, min(1.0, (max(p) - 8) / 52.0))
            k = 1.0 / max(a, 0.2)
            o[x, y] = (min(255, int(p[0] * k)), min(255, int(p[1] * k)), min(255, int(p[2] * k)), int(a * 255))
        else:
            o[x, y] = (p[0], p[1], p[2], 255)
box = cut.getchannel("A").point(lambda v: 255 if v > 12 else 0).getbbox()
side = max(box[2] - box[0], box[3] - box[1])
sq = Image.new("RGBA", (side, side))
sq.alpha_composite(cut.crop(box), ((side - (box[2] - box[0])) // 2, (side - (box[3] - box[1])) // 2))
sq.resize((400, 400), Image.LANCZOS).save(OUT + "shield_icon.png")
print("ok shield", box)
