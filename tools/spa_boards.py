#!/usr/bin/env python3
"""Paints over the sponsor boards of the Spa model with the game's own name, in the three colours of the HUD.

The model comes with real brands on its boards and flags (fuel, a parcel service, a soft drink, tyres, radio
stations, the game it came from). tools/fix_spa.py calls paint() for each picture in BOARDS while it writes
spa.glb. The circuit's own name, the numbers and the medical signs stay as they are.
Run alone, it writes the painted pictures next to the given model for a look:  python3 tools/spa_boards.py <glb>"""
import io, os, sys
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from suzuka_boards import _word, RED, BLACK, WHITE


def _board(im, box, style, upright=False):
    """One board in box (x0, y0, x1, y1). style: "white" (black word, red slant), "red" (white word),
    "black" (white word over a red edge). upright: the word reads from bottom to top, for tall flags."""
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    if upright:
        w, h = h, w
    b = Image.new("RGB", (w, h), WHITE)
    d = ImageDraw.Draw(b)
    if style == "white":
        s = h * 0.22
        if w > h * 1.6:              # room for the slant beside the word
            d.polygon([(w * 0.06 + s, h * 0.24), (w * 0.06 + s * 1.9, h * 0.24), (w * 0.06 + s * 0.9, h * 0.76), (w * 0.06, h * 0.76)], fill=RED)
            _word(b, (int(w * 0.14), 0, w, h), BLACK, height=0.5)
        else:
            _word(b, (0, 0, w, h), BLACK, height=0.5)
    elif style == "red":
        _word(b, (0, 0, w, h), WHITE, fill=RED, height=0.56)
    else:
        d.rectangle((0, 0, w, h), fill=BLACK)
        _word(b, (0, 0, w, h), WHITE, height=0.5)
        d.rectangle((0, h - max(h // 12, 1), w, h), fill=RED)
    if upright:
        b = b.transpose(Image.Transpose.ROTATE_90)
    im.paste(b, (x0, y0))


def _texts(im):
    """The big sheet of boards (2048 x 1024)."""
    for box, style in [
        ((1648, 0, 2048, 348), "white"),     # a brasserie and a fuel brand
        ((1624, 350, 2048, 508), "white"),   # a studio
        ((0, 512, 610, 702), "white"),       # a car lease firm
        ((610, 512, 1222, 702), "red"),      # a parcel service
        ((0, 704, 1024, 896), "red"),        # a fuel brand
        ((0, 896, 1024, 1024), "black"),     # a soft drink
        ((1026, 706, 1532, 1024), "white"),  # a tyre brand
        ((1540, 750, 1642, 834), "red"),     # radio stations
        ((1660, 750, 2048, 834), "black"),
    ]:
        _board(im, box, style)
    _board(im, (1478, 512, 1530, 702), "red", upright=True)        # a racing team
    _board(im, (1532, 512, 1570, 702), "black", upright=True)      # a welcome with a soft drink under it


def _texts_new(im):
    """The small sheet (256 x 128): the name of another circuit, the game the model came from and a fuel brand."""
    _board(im, (0, 0, 128, 25), "white")
    _board(im, (128, 0, 256, 25), "black")
    _board(im, (0, 25, 128, 77), "black")
    _board(im, (128, 25, 256, 77), "white")


def _flag(im, style):
    """The tall flags. The model lays their picture on mirrored, as seen from the road, so it is painted mirrored."""
    _board(im, (0, 0) + im.size, style, upright=True)
    im.paste(im.transpose(Image.Transpose.FLIP_LEFT_RIGHT))


def _flag_black(im):
    _flag(im, "black")


def _flag_red(im):
    _flag(im, "red")


## Picture number in the model -> how it is painted
BOARDS = {43: _texts, 0: _texts_new, 65: _flag_black, 66: _flag_red}


def paint(index, data):
    im = Image.open(io.BytesIO(data)).convert("RGB")
    BOARDS[index](im)
    out = io.BytesIO(); im.save(out, "PNG", optimize=True)
    return out.getvalue()


if __name__ == "__main__":
    import json, struct
    src = open(sys.argv[1], "rb").read()
    jl, = struct.unpack_from("<I", src, 12); j = json.loads(src[20:20 + jl]); B = src[28 + jl:]
    for n in BOARDS:
        v = j["bufferViews"][j["images"][n]["bufferView"]]; o = v.get("byteOffset", 0)
        path = "spa_board_%d.png" % n
        open(path, "wb").write(paint(n, B[o:o + v["byteLength"]]))
        print("painted", path)
