#!/usr/bin/env python3
"""Draws race liveries for the cars whose models have no layout for a painted body. car_wrap.gdshader lays each
picture around the car from the left, the right and above, like a vinyl wrap.
Run it in the project folder; it writes liveries/wraps/*.webp. Needs Pillow. With names behind it, only those.

Everything is in metres in car space: z is along the car (front negative), y up from the road, x to the right.
One picture holds three views below each other: left side, right side, from above (front to the left)."""
import os, sys
from PIL import Image, ImageDraw, ImageFont

LONG, HIGH, WIDE = 5.4, 1.8, 2.2        # metres in the picture; BOX in car_wrap.gdshader
LOW = 0.1                               # height of the lower edge of the side views
PX = 2048 / LONG                        # pixels per metre
SS = 2                                  # drawn this much larger, for smooth edges
H_SIDE, H_TOP = 684, 832                # rows of each view

WHITE, BLACK, RED = (232, 232, 228), (9, 9, 10), (140, 8, 16)


def font(size, weight=800):
    f = ImageFont.truetype("fonts/Saira-Italic.ttf", round(size * PX * SS))
    try:
        f.set_variation_by_axes([weight] if len(f.get_variation_axes()) == 1 else [weight, 100])
    except OSError:
        pass
    return f


class Wrap:
    """`size` is the car's wrap_scale: the picture then covers that much more, and everything is still given in metres."""
    def __init__(self, base, size=1.0):
        self.size = size
        self.left, self.right = (Image.new("RGB", (2048 * SS, H_SIDE * SS), base) for _ in range(2))
        self.top = Image.new("RGB", (2048 * SS, H_TOP * SS), base)

    def _side(self, z, y, right):
        z, y = z / self.size, y / self.size
        x = (z + LONG / 2) * PX * SS
        return (2048 * SS - x if right else x, (H_SIDE / PX + LOW - y) * PX * SS)

    def _top(self, z, x):
        z, x = z / self.size, x / self.size
        return ((z + LONG / 2) * PX * SS, (H_TOP / PX / 2 - x) * PX * SS)

    def side(self, points, colour):
        """A shape on both sides, points as (z, y)."""
        for img, right in ((self.left, False), (self.right, True)):
            ImageDraw.Draw(img).polygon([self._side(z, y, right) for z, y in points], fill=colour)

    def above(self, points, colour, both=True):
        """A shape seen from above, points as (z, x); `both` repeats it on the other half of the car."""
        d = ImageDraw.Draw(self.top)
        d.polygon([self._top(z, x) for z, x in points], fill=colour)
        if both:
            d.polygon([self._top(z, -x) for z, x in points], fill=colour)

    def disc(self, z, y, r, colour):
        for img, right in ((self.left, False), (self.right, True)):
            x, v = self._side(z, y, right)
            k = r / self.size * PX * SS
            ImageDraw.Draw(img).ellipse([x - k, v - k, x + k, v + k], fill=colour)

    def disc_above(self, z, x, r, colour):
        u, v = self._top(z, x)
        k = r / self.size * PX * SS
        ImageDraw.Draw(self.top).ellipse([u - k, v - k, u + k, v + k], fill=colour)

    def _text(self, img, at, text, size, colour, turn=0.0, weight=800):
        f = font(size / self.size, weight)
        b = f.getbbox(text)
        t = Image.new("L", (b[2] - b[0] + 8, b[3] - b[1] + 8), 0)
        ImageDraw.Draw(t).text((4 - b[0], 4 - b[1]), text, font=f, fill=255)
        t = t.rotate(turn, expand=True, resample=Image.BICUBIC)
        img.paste(Image.new("RGB", t.size, colour), (round(at[0] - t.width / 2), round(at[1] - t.height / 2)), t)

    def write(self, z, y, text, size, colour, tilt=0.0, weight=800):
        """The same words on both sides, readable on both. `tilt` in degrees: rising to the rear."""
        self._text(self.left, self._side(z, y, False), text, size, colour, tilt, weight)
        self._text(self.right, self._side(z, y, True), text, size, colour, -tilt, weight)

    def write_above(self, z, x, text, size, colour, from_front=False, weight=800):
        self._text(self.top, self._top(z, x), text, size, colour, -90 if from_front else 0, weight)

    def save(self, name):
        out = Image.new("RGB", (2048 * SS, (H_SIDE * 2 + H_TOP) * SS))
        out.paste(self.left, (0, 0))
        out.paste(self.right, (0, H_SIDE * SS))
        out.paste(self.top, (0, H_SIDE * 2 * SS))
        out.resize((2048, H_SIDE * 2 + H_TOP), Image.LANCZOS).save("liveries/wraps/%s.webp" % name, quality=92)


def band(z0, z1, width, y0=LOW, y1=1.9):
    """A slanted stripe: z0 is where its front edge stands at the bottom, z1 at the top."""
    return [(z0, y0), (z1, y1), (z1 + width, y1), (z0 + width, y0)]


def porsche():
    w = Wrap(WHITE)
    w.side([(0.35, LOW), (1.75, 1.9), (2.7, 1.9), (2.7, LOW)], RED)          # the tail is red, cut at an angle
    w.side(band(0.17, 1.57, 0.10), BLACK)
    w.side([(-2.7, LOW), (-2.7, 0.52), (-1.2, 0.40), (0.4, 0.34), (0.4, LOW)], RED)
    w.above([(1.2, 0), (1.35, 1.1), (2.7, 1.1), (2.7, 0)], RED)
    w.above([(-2.7, 0), (-2.7, 1.1), (-2.15, 1.1), (-2.0, 0)], RED)
    w.write(0.03, 0.70, "27", 0.34, BLACK)
    w.write(1.98, 0.66, "REDLINE", 0.09, WHITE)
    w.save("porsche_911")


def golf():
    w = Wrap(WHITE)
    for start, width, colour in ((0.42, 0.34, RED), (0.82, 0.16, BLACK), (1.04, 0.08, (120, 122, 126))):
        w.side(band(start, start + 0.95, width), colour)
    w.side([(-2.7, LOW), (-2.7, 0.60), (2.7, 0.60), (2.7, LOW)], BLACK)      # everything below the rubber strip
    for x, width, colour in ((0.10, 0.34, RED), (0.50, 0.16, BLACK)):        # the stripes run on over bonnet and roof
        w.above([(-2.7, x), (2.7, x), (2.7, x + width), (-2.7, x + width)], colour, False)
    w.write(-0.28, 0.80, "16", 0.30, BLACK)
    w.write(-1.12, 0.845, "REDLINE", 0.10, RED)
    w.write_above(1.15, -0.32, "16", 0.40, BLACK)
    w.save("golf_gti")


def tucson():
    sand = (176, 150, 108)
    w = Wrap(sand)
    ridge = [(-2.7, 0.62), (-1.9, 0.80), (-1.45, 0.66), (-0.75, 0.90), (-0.35, 0.72), (0.35, 0.98), (0.8, 0.78),
             (1.5, 1.16), (2.0, 0.98), (2.7, 1.34)]
    w.side([(z, y + 0.07) for z, y in ridge] + [(2.7, LOW), (-2.7, LOW)], RED)      # mountains along the side
    w.side(ridge + [(2.7, LOW), (-2.7, LOW)], (22, 22, 21))
    w.above([(-2.7, 0), (-2.7, 0.30), (-0.9, 0.46), (-0.9, 0)], (22, 22, 21))
    w.above([(-2.7, 0.30), (-2.7, 0.36), (-0.9, 0.52), (-0.9, 0.46)], RED)
    w.side([(-0.62, 0.78), (-0.58, 1.17), (0.06, 1.17), (0.02, 0.78)], WHITE)
    w.write(-0.28, 0.975, "44", 0.29, BLACK)
    w.write(0.80, 1.03, "REDLINE", 0.13, (22, 22, 21))
    w.write_above(-1.5, 0, "44", 0.36, WHITE, True)
    w.save("hyundai_tucson")


def s500():
    w = Wrap((118, 6, 14))
    cream = (226, 214, 186)
    w.side([(-2.7, 0.90), (2.7, 0.98), (2.7, 1.005), (-2.7, 0.925)], cream)
    w.side([(-2.7, LOW), (-2.7, 0.44), (2.7, 0.44), (2.7, LOW)], (14, 14, 15))
    w.disc(-0.28, 0.745, 0.265, cream)
    w.write(-0.28, 0.745, "35", 0.30, BLACK)
    w.write(0.62, 0.72, "REDLINE", 0.12, cream)
    w.disc_above(-1.65, 0, 0.36, cream)
    w.write_above(-1.65, 0, "35", 0.42, BLACK, True)
    w.disc_above(0.45, 0, 0.42, cream)
    w.write_above(0.45, 0, "35", 0.50, BLACK)
    w.save("mercedes_s500")


def zafira():
    yellow = (222, 158, 14)
    w = Wrap(yellow)
    size = 0.085                                   # the chequers of a taxi, all along the car
    for row in range(3):
        for i in range(-32, 32):
            z, y = i * size, 0.715 + row * size
            w.side([(z, y), (z + size, y), (z + size, y + size), (z, y + size)], BLACK if (i + row) % 2 else WHITE)
    w.side([(-0.80, 0.69), (-0.74, 1.06), (-0.10, 1.06), (-0.16, 0.69)], BLACK)
    w.write(-0.45, 0.875, "07", 0.28, yellow)
    w.side([(0.22, 0.69), (0.24, 1.0), (1.02, 1.0), (1.00, 0.69)], yellow)
    w.write(0.62, 0.845, "TRACK TAXI", 0.135, BLACK)
    for row in range(2):
        for i in range(-13, 13):
            x = i * size
            z = -1.02 + row * size
            w.above([(z, x), (z, x + size), (z + size, x + size), (z + size, x)], BLACK if (i + row) % 2 else WHITE, False)
    w.write_above(0.7, 0, "TRACK TAXI", 0.36, BLACK)
    w.write_above(-1.72, 0, "07", 0.32, BLACK, True)
    w.save("opel_zafira")


def challenger():
    orange = (196, 66, 8)
    w = Wrap(orange)
    w.side([(-2.7, 0.79), (0.95, 0.79), (2.7, 0.93), (2.7, 0.74), (0.95, 0.62), (-2.7, 0.70)], BLACK)
    w.side([(-2.7, LOW), (-2.7, 0.40), (2.7, 0.40), (2.7, LOW)], BLACK)
    w.above([(-2.7, 0), (-2.7, 0.58), (-0.8, 0.50), (-0.8, 0)], BLACK)
    w.above([(-2.7, 0.62), (-2.7, 0.66), (-0.8, 0.58), (-0.8, 0.54)], BLACK)
    w.above([(1.4, 0), (1.4, 0.50), (2.7, 0.56), (2.7, 0)], BLACK)
    w.disc(-0.05, 0.665, 0.25, WHITE)
    w.write(-0.05, 0.665, "70", 0.29, BLACK)
    w.write(1.72, 0.765, "REDLINE", 0.105, orange)
    w.write_above(2.02, 0, "REDLINE", 0.17, WHITE, True)
    w.save("dodge_challenger")


def evoque():
    navy = (10, 22, 52)
    w = Wrap(WHITE)
    w.side([(0.55, LOW), (-0.05, 1.9), (2.7, 1.9), (2.7, LOW)], navy)
    w.side([(0.43, LOW), (-0.17, 1.9), (-0.05, 1.9), (0.55, LOW)], RED)
    w.side([(-2.7, LOW), (-2.7, 0.66), (0.40, 0.66), (0.55, LOW)], navy)
    w.above([(-0.02, 0), (-0.06, 1.1), (2.7, 1.1), (2.7, 0)], navy)
    w.above([(-0.14, 0), (-0.18, 1.1), (-0.06, 1.1), (-0.02, 0)], RED)
    w.above([(-2.7, 0.0), (-2.7, 0.26), (-0.9, 0.36), (-0.9, 0)], navy)
    w.write(-0.30, 0.93, "21", 0.36, navy)
    w.write(0.93, 1.03, "REDLINE", 0.12, WHITE)
    w.write_above(1.1, 0, "21", 0.60, WHITE)
    w.save("range_rover_evoque")


def raptor():
    sand, dark = (196, 182, 150), (26, 27, 29)
    w = Wrap(sand)
    w.side([(-2.7, LOW), (-2.7, 0.98), (-0.5, 0.98), (0.55, LOW)], dark)
    w.side([(0.62, LOW), (-0.43, 0.98), (-0.25, 0.98), (0.80, LOW)], RED)
    w.side([(1.02, LOW), (-0.62, 1.9), (-0.34, 1.9), (1.30, LOW)], dark)
    w.side([(1.5, LOW), (0.3, 1.5), (0.42, 1.5), (1.62, LOW)], RED)
    w.above([(-2.7, 0.0), (-2.7, 0.34), (-1.0, 0.42), (-1.0, 0)], dark)
    w.above([(-0.5, 0), (-0.5, 0.95), (-0.32, 0.95), (-0.32, 0)], RED)
    w.disc(-0.30, 1.16, 0.25, WHITE)
    w.write(-0.30, 1.16, "84", 0.30, BLACK)
    w.write(-0.80, 0.76, "REDLINE", 0.12, WHITE)
    w.write_above(0.35, 0, "84", 0.62, dark)
    w.save("ford_raptor_r")


def smart():
    w = Wrap(WHITE)
    w.side([(-2.7, LOW), (-2.7, 0.58), (2.7, 0.50), (2.7, LOW)], BLACK)
    w.side([(-2.7, 0.58), (-2.7, 0.64), (2.7, 0.56), (2.7, 0.50)], RED)
    w.side([(0.62, LOW), (0.22, 1.9), (2.7, 1.9), (2.7, LOW)], RED)
    w.above([(0.36, 0), (0.30, 1.1), (2.7, 1.1), (2.7, 0)], RED)
    w.disc(-0.22, 0.86, 0.19, BLACK)
    w.write(-0.22, 0.86, "3", 0.27, WHITE)
    w.save("smart_fortwo")


def twingo():
    yellow = (226, 168, 14)
    w = Wrap(yellow)
    w.side([(0.75, LOW), (0.05, 1.9), (2.7, 1.9), (2.7, LOW)], BLACK)
    w.side([(0.57, LOW), (-0.13, 1.9), (-0.03, 1.9), (0.67, LOW)], BLACK)
    w.side([(-2.7, LOW), (-2.7, 0.40), (0.55, 0.40), (0.65, LOW)], BLACK)
    w.above([(0.10, 0), (0.06, 1.1), (2.7, 1.1), (2.7, 0)], BLACK)
    w.above([(-2.7, 0.10), (-2.7, 0.30), (0.1, 0.30), (0.1, 0.10)], BLACK)
    w.disc(-0.26, 0.76, 0.215, WHITE)
    w.write(-0.26, 0.76, "58", 0.26, BLACK)
    w.write(0.98, 0.80, "REDLINE", 0.10, yellow)
    w.write_above(0.75, 0, "58", 0.5, yellow)
    w.save("renault_twingo")


def aventador():
    green = (112, 176, 18)
    w = Wrap((16, 17, 18))
    w.side([(0.55, LOW), (1.35, 1.9), (2.7, 1.9), (2.7, LOW)], green)
    w.side(band(0.36, 1.16, 0.09), green)
    w.side([(-2.7, LOW), (-2.7, 0.36), (0.45, 0.30), (0.45, LOW)], green)
    w.above([(-2.7, 0.0), (-2.7, 0.16), (2.7, 0.30), (2.7, 0)], green)
    w.above([(-2.7, 0.22), (-2.7, 0.27), (2.7, 0.43), (2.7, 0.37)], WHITE)
    w.write(-0.30, 0.62, "63", 0.30, WHITE)
    w.write(1.80, 0.66, "REDLINE", 0.11, (16, 17, 18))
    w.write_above(-0.05, 0, "63", 0.42, (16, 17, 18))
    w.save("lamborghini_aventador")


def mx5():
    blue = (18, 74, 160)
    w = Wrap(WHITE)
    w.side([(-2.7, LOW), (-2.7, 0.50), (0.9, 0.42), (2.7, 0.80), (2.7, LOW)], blue)
    w.side([(-2.7, 0.50), (-2.7, 0.55), (0.9, 0.47), (2.7, 0.85), (2.7, 0.80), (0.9, 0.42)], RED)
    w.above([(-2.7, 0.14), (-2.7, 0.42), (2.7, 0.42), (2.7, 0.14)], blue)
    w.above([(-2.7, 0.46), (-2.7, 0.50), (2.7, 0.50), (2.7, 0.46)], RED)
    w.disc(0.03, 0.645, 0.20, BLACK)
    w.write(0.03, 0.645, "89", 0.23, WHITE)
    w.write_above(1.62, 0, "REDLINE", 0.10, BLACK, True)
    w.save("mazda_mx5")


def daf():
    w = Wrap(WHITE, 1.75)
    w.side([(-3.2, LOW), (-3.2, 1.35), (-2.3, 1.35), (-1.2, 2.2), (-1.2, LOW)], BLACK)
    w.side([(-3.2, 1.35), (-3.2, 1.50), (-2.36, 1.50), (-1.2, 2.40), (-1.2, 2.2), (-2.3, 1.35)], RED)
    w.above([(-3.2, 0), (-3.2, 0.5), (-1.0, 0.5), (-1.0, 0)], BLACK)
    w.above([(-3.2, 0.5), (-3.2, 0.62), (-1.0, 0.62), (-1.0, 0.5)], RED)
    w.write(-2.17, 1.16, "REDLINE", 0.20, WHITE)
    w.write(-1.50, 2.55, "07", 0.28, BLACK)
    w.save("daf_cf")


def lct():
    w = Wrap(WHITE, 1.6)
    w.side([(0.2, LOW), (1.7, 3.0), (3.4, 3.0), (3.4, LOW)], RED)
    w.side([(-0.15, LOW), (1.35, 3.0), (1.55, 3.0), (0.05, LOW)], BLACK)
    w.side([(-3.2, LOW), (-3.2, 1.0), (-0.95, 1.0), (-0.95, LOW)], RED)
    w.above([(0.9, 0), (0.9, 1.2), (3.4, 1.2), (3.4, 0)], RED)
    w.above([(0.55, 0), (0.55, 1.2), (0.75, 1.2), (0.75, 0)], BLACK)
    w.write(0.02, 2.20, "REDLINE", 0.34, BLACK)
    w.write(2.25, 1.55, "EXPRESS", 0.34, WHITE)
    w.write(-0.28, 1.45, "24", 0.60, RED)
    w.write_above(2.0, 0, "24", 1.0, WHITE)
    w.save("lct_3000")


os.makedirs("liveries/wraps", exist_ok=True)
for draw in (porsche, golf, tucson, s500, zafira, challenger, evoque, raptor, smart, twingo, aventador, mx5, daf, lct):
    if len(sys.argv) < 2 or draw.__name__ in sys.argv[1:]:
        draw()
