#!/usr/bin/env python3
"""Paints over the sponsor boards of the Suzuka model with the game's own name, in the three colours of the HUD.

The model comes with real brands on its boards and buildings (one of them for cigarettes). tools/fix_suzuka.py calls
paint() for each picture in BOARDS while it writes suzuka.glb; Godot then takes the new pictures out of the model
(suzuka_<n>.png) when it imports it. Run alone, it repaints those files in place:  python3 tools/suzuka_boards.py"""
import io, sys
from PIL import Image, ImageDraw, ImageFont

RED = (158, 11, 19)          # ui_style.gd RED
BLACK = (6, 6, 7)
WHITE = (245, 245, 245)
WORD = "REDLINE"
FONT = "fonts/Saira-Italic.ttf"


def _font(size, weight=800):
    f = ImageFont.truetype(FONT, size)
    try:
        f.set_variation_by_axes([weight, 100])
    except OSError:
        pass                  # not a variable font: its own weight
    return f


def _word(im, box, colour, fill=None, height=0.62):
    """WORD as large as fits in box (x0, y0, x1, y1), centred, on fill if given."""
    d = ImageDraw.Draw(im)
    x0, y0, x1, y1 = box
    if fill:
        d.rectangle(box, fill=fill)
    size = max(int((y1 - y0) * height / 0.72), 6)
    while size > 6:
        f = _font(size)
        l, t, r, b = d.textbbox((0, 0), WORD, font=f)
        if r - l <= (x1 - x0) * 0.86 and b - t <= (y1 - y0) * height:
            break
        size -= 1
    d.text(((x0 + x1 - (r - l)) / 2 - l, (y0 + y1 - (b - t)) / 2 - t), WORD, font=f, fill=colour)


def _rows(im, test, share=0.5, gap=0):
    """Ranges of rows where this share of pixels pass test; ranges closer than gap rows are one."""
    px = im.load(); w, h = im.size; out = []; start = None
    for y in range(h + 1):
        hit = y < h and sum(test(px[x, y]) for x in range(0, w, 4)) > w / 4 * share
        if hit and start is None: start = y
        if not hit and start is not None: out.append((start, y)); start = None
    merged = []
    for r in out:
        if merged and r[0] - merged[-1][1] <= gap: merged[-1] = (merged[-1][0], r[1])
        else: merged.append(r)
    return merged


def _facade(im):
    """The building with two blue bands of names: black bands with the word in white."""
    blue = lambda p: p[2] > 140 and p[0] < 90
    for y0, y1 in _rows(im, blue, 0.25, im.size[1] // 40):    # the white letters break the blue rows
        if y1 - y0 < 12:
            continue
        w = im.size[0]
        ImageDraw.Draw(im).rectangle((0, y0, w, y1), fill=BLACK)
        parts = 2 if y1 - y0 < im.size[1] / 8 else 1        # the narrow band carries the name twice
        for k in range(parts):
            _word(im, (k * w // parts, y0, (k + 1) * w // parts, y1), WHITE)
        ImageDraw.Draw(im).rectangle((0, y1 - max((y1 - y0) // 14, 2), w, y1), fill=RED)


def _red_letters(im):
    """Red letters on a light strip: the word in red on the same light colour."""
    px = im.load(); w, h = im.size
    pts = [(x, y) for y in range(h) for x in range(w) if px[x, y][0] > 140 and px[x, y][1] < 90]
    ys = [p[1] for p in pts]
    y0, y1 = max(min(ys) - 3, 0), min(max(ys) + 3, h - 1)
    light = px[2, y1]
    _word(im, (0, y0, w, y1), RED, fill=light, height=0.8)


def _white_board(im):
    """A white board with a dark logo: a clean white board, a red slant and the word in black."""
    w, h = im.size
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, w, h), fill=WHITE)
    s = h * 0.22
    d.polygon([(w * 0.1 + s, h * 0.24), (w * 0.1 + s * 1.9, h * 0.24), (w * 0.1 + s * 0.9, h * 0.76), (w * 0.1, h * 0.76)], fill=RED)
    _word(im, (int(w * 0.18), 0, w, h), BLACK, height=0.5)


def _blue_board(im):
    """A blue board between white edges: the same board in red with the word in white."""
    blue = lambda p: p[2] > 110 and p[0] < 80
    rows = [r for r in _rows(im, blue) if r[1] - r[0] > 8]
    y0, y1 = rows[0][0], rows[-1][1]
    _word(im, (0, y0, im.size[0], y1), WHITE, fill=RED, height=0.6)


## Picture number in the model -> how it is painted
BOARDS = {27: _facade, 40: _red_letters, 70: _white_board, 75: _blue_board}


def paint(index, data):
    im = Image.open(io.BytesIO(data)).convert("RGB")
    BOARDS[index](im)
    out = io.BytesIO(); im.save(out, "PNG", optimize=True)
    return out.getvalue()


if __name__ == "__main__":
    for n in BOARDS:
        path = "suzuka_%d.png" % n
        data = open(path, "rb").read()
        open(path, "wb").write(paint(n, data))
        print("painted", path)
