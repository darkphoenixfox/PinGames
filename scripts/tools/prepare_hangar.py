"""Redline Zero: the jet select screen's pictures (D-780, D-783).

    python scripts/tools/prepare_hangar.py [<the carrier's picture>]

In:  the director's picture of the empty deck (944 x 1115), if given
     scripts/tools/ref/hangar_jets_reference.png (944 x 1115, see-through round
     the two jets, each where it stands on the deck)
Out: assets/textures/shmup/hangar.png        the deck
     assets/textures/shmup/hangar_jet_0.png  the dark jet (left)
     assets/textures/shmup/hangar_jet_1.png  the white jet (right)
Prints where each jet's picture goes, in the deck's pixels (the game's HANGAR_JET_BOX).
"""
import sys
from PIL import Image

OUT = "assets/textures/shmup/"
if len(sys.argv) > 1:
    Image.open(sys.argv[1]).convert("RGB").save(OUT + "hangar.png")
src = Image.open("scripts/tools/ref/hangar_jets_reference.png").convert("RGBA")
W, H = src.size
for i, box in enumerate(((0, 0, W // 2, H), (W // 2, 0, W, H))):
    half = src.crop(box)
    bb = half.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()
    half.crop(bb).save(OUT + "hangar_jet_%d.png" % i)
    print(i, "Rect2(%d, %d, %d, %d)" % (box[0] + bb[0], bb[1], bb[2] - bb[0], bb[3] - bb[1]))
