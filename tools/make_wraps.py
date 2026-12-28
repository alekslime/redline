#!/usr/bin/env python3
"""Draws race liveries for the cars whose models have no layout for a painted body. car_wrap.gdshader lays each
picture around the car from the left, the right and above, like a vinyl wrap. Each is a made-up firm, or a
cheeky take on a real one (GHL, FedUp, Gulp Oil...), with its slogan, phone number and small print.
Run it in the project folder; it writes liveries/wraps/*.webp. Needs Pillow. With names behind it, only those.

Everything is in metres in car space: z is along the car (front negative), y up from the road, x to the right.
One picture holds three views below each other: left side, right side, from above (front to the left)."""
import math, os, sys
from PIL import Image, ImageDraw, ImageFont

LONG, HIGH, WIDE = 5.4, 1.8, 2.2        # metres in the picture; BOX in car_wrap.gdshader
LOW = 0.1                               # height of the lower edge of the side views
PX = 2048 / LONG                        # pixels per metre
SS = 2                                  # drawn this much larger, for smooth edges
H_SIDE, H_TOP = 684, 832                # rows of each view

WHITE, BLACK, RED = (232, 232, 228), (9, 9, 10), (140, 8, 16)


def font(size, weight=800, upright=False, width=100):
    f = ImageFont.truetype("fonts/Saira.ttf" if upright else "fonts/Saira-Italic.ttf", round(size * PX * SS))
    try:
        f.set_variation_by_axes([weight] if len(f.get_variation_axes()) == 1 else [weight, width])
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

    def _text(self, img, at, text, size, colour, turn=0.0, weight=800, upright=False, width=100):
        f = font(size / self.size, weight, upright, width)
        b = f.getbbox(text)
        t = Image.new("L", (b[2] - b[0] + 8, b[3] - b[1] + 8), 0)
        ImageDraw.Draw(t).text((4 - b[0], 4 - b[1]), text, font=f, fill=255)
        t = t.rotate(turn, expand=True, resample=Image.BICUBIC)
        img.paste(Image.new("RGB", t.size, colour), (round(at[0] - t.width / 2), round(at[1] - t.height / 2)), t)

    def write(self, z, y, text, size, colour, tilt=0.0, weight=800, upright=False, width=100):
        """The same words on both sides, readable on both. `tilt` in degrees: rising to the rear."""
        self._text(self.left, self._side(z, y, False), text, size, colour, tilt, weight, upright, width)
        self._text(self.right, self._side(z, y, True), text, size, colour, -tilt, weight, upright, width)

    def words(self, z, y, parts, size, weight=800, upright=False, width=100):
        """Words of different colours side by side, the whole centred on z: parts = [(text, colour), ...].
        Both sides read from left to right, so on the right side they are laid out the other way along the car."""
        f = font(size / self.size, weight, upright, width)
        widths = [f.getlength(t) / (PX * SS) for t, _ in parts]
        at = -sum(widths) / 2                      # in picture metres from the middle of the whole
        for (t, c), w in zip(parts, widths):
            shift = (at + w / 2) * PX * SS
            for img, right in ((self.left, False), (self.right, True)):
                x, v = self._side(z, y, right)
                self._text(img, (x + shift, v), t, size, c, 0, weight, upright, width)
            at += w

    def sticker(self, z, y, w, h, colour, text="", ink=WHITE, size=None, weight=800, upright=False):
        """A small sticker (a sponsor's), w x h metres, centred on (z, y), with words on it."""
        self.side([(z - w / 2, y - h / 2), (z + w / 2, y - h / 2), (z + w / 2, y + h / 2), (z - w / 2, y + h / 2)], colour)
        if text:
            self.write(z, y, text, size or h * 0.62, ink, 0, weight, upright)

    def lines(self, z0, z1, y, gap, count, thick, colour, slant=0.0):
        """Speed lines: `count` bars from z0 to z1, one above the other."""
        for k in range(count):
            yy = y + k * gap
            self.side([(z0 + slant * k, yy), (z1, yy), (z1, yy + thick), (z0 + slant * k, yy + thick)], colour)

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
    # MARTINO RACING: a white car with the dark blue, light blue and red bands of a famous drinks firm's racing team
    navy, sky, red = (12, 40, 96), (58, 150, 210), (200, 22, 32)
    w = Wrap(WHITE)
    for y0, colour in ((0.40, navy), (0.47, sky), (0.54, red)):      # the bands run along and rise over the rear wheel
        w.side([(-2.7, y0), (0.2, y0), (1.1, y0 + 0.28), (2.7, y0 + 0.28), (2.7, y0 + 0.335), (1.1, y0 + 0.335),
                (0.2, y0 + 0.055), (-2.7, y0 + 0.055)], colour)
    for x, colour in ((0.08, navy), (0.16, sky), (0.24, red)):
        w.above([(-2.7, x), (2.7, x), (2.7, x + 0.06), (-2.7, x + 0.06)], colour)
    w.disc(-0.05, 0.82, 0.19, WHITE)
    w.write(-0.05, 0.82, "27", 0.27, navy)
    w.words(-1.30, 0.74, [("MARTINO", navy), (" RACING", red)], 0.10, 900)
    w.write(-1.30, 0.665, "the spirit of the aperitivo", 0.04, navy, weight=500)
    w.sticker(1.55, 0.56, 0.36, 0.08, (250, 210, 0), "PIRELLO", BLACK, weight=900)
    w.sticker(1.55, 0.46, 0.30, 0.07, red, "BOSK", WHITE, weight=900)
    w.sticker(-0.05, 0.47, 0.34, 0.06, navy, "BREMBI", WHITE, weight=900)
    w.write_above(-1.6, 0, "MARTINO", 0.30, navy, True, 900)
    w.write_above(0.9, 0, "27", 0.55, navy)
    w.save("porsche_911")


def golf():
    # PIZZA PRONTO: the hot hatch that brings your pizza, in the colours of the flag of Italy
    green, red, cheese = (0, 130, 66), (206, 33, 39), (246, 196, 72)
    w = Wrap(WHITE)
    w.side([(-2.7, LOW), (-2.7, 0.52), (2.7, 0.52), (2.7, LOW)], green)
    w.side([(-2.7, 0.52), (-2.7, 0.57), (2.7, 0.57), (2.7, 0.52)], red)
    w.disc(1.30, 0.80, 0.30, (186, 104, 36))                     # the pizza on the rear quarter: crust, cheese, salami
    w.disc(1.30, 0.80, 0.25, cheese)
    for dz, dy in ((-0.10, 0.08), (0.09, 0.10), (0.0, -0.06), (-0.12, -0.10), (0.13, -0.08), (0.02, 0.02)):
        w.disc(1.30 + dz, 0.80 + dy, 0.04, red)
    w.write(-0.20, 0.86, "PIZZA PRONTO", 0.17, red, weight=900)
    w.write(-0.20, 0.72, "0800 PRONTO  ·  30 min or it's free", 0.055, green, weight=600)
    w.write(-0.20, 0.645, "* free means a cold one, sorry", 0.032, (90, 90, 90), weight=400)
    w.disc(-1.55, 0.86, 0.12, green)
    w.write(-1.55, 0.86, "16", 0.13, WHITE)
    for x, colour in ((0.10, green), (0.30, red)):
        w.above([(-2.7, x), (2.7, x), (2.7, x + 0.16), (-2.7, x + 0.16)], colour, False)
    w.disc_above(0.9, -0.05, 0.42, (186, 104, 36))
    w.disc_above(0.9, -0.05, 0.36, cheese)
    w.write_above(0.9, -0.05, "PRONTO!", 0.20, red)
    w.save("golf_gti")


def tucson():
    # SUMMIT TRAIL CO.: outdoor gear, with the mountains along the side
    sand, dark, snow = (176, 150, 108), (22, 22, 21), (238, 238, 232)
    w = Wrap(sand)
    ridge = [(-2.7, 0.62), (-1.9, 0.80), (-1.45, 0.66), (-0.75, 0.90), (-0.35, 0.72), (0.35, 0.98), (0.8, 0.78),
             (1.5, 1.16), (2.0, 0.98), (2.7, 1.34)]
    w.side([(z, y + 0.07) for z, y in ridge] + [(2.7, LOW), (-2.7, LOW)], RED)
    w.side(ridge + [(2.7, LOW), (-2.7, LOW)], dark)
    for (z, y) in ((-0.75, 0.90), (0.35, 0.98), (1.5, 1.16)):        # snow on the peaks
        w.side([(z - 0.14, y - 0.06), (z, y), (z + 0.14, y - 0.06), (z + 0.05, y - 0.04), (z, y - 0.08), (z - 0.05, y - 0.04)], snow)
    w.above([(-2.7, 0), (-2.7, 0.30), (-0.9, 0.46), (-0.9, 0)], dark)
    w.above([(-2.7, 0.30), (-2.7, 0.36), (-0.9, 0.52), (-0.9, 0.46)], RED)
    w.write(-0.25, 0.53, "SUMMIT TRAIL CO.", 0.13, sand, weight=900)
    w.write(-0.25, 0.42, "gear for the long way round  ·  est. 1987", 0.045, snow, weight=500)
    w.sticker(1.55, 0.50, 0.42, 0.09, (240, 180, 0), "KUMBO TYRES", BLACK, weight=900)
    w.sticker(1.55, 0.38, 0.42, 0.08, snow, "TrekNav GPS", dark, weight=800)
    w.side([(-0.62, 0.78), (-0.58, 1.17), (0.06, 1.17), (0.02, 0.78)], WHITE)
    w.write(-0.28, 0.975, "44", 0.29, BLACK)
    w.write_above(-1.5, 0, "44", 0.36, WHITE, True)
    w.write_above(0.6, 0, "SUMMIT", 0.36, dark)
    w.save("hyundai_tucson")


def s500():
    # GULP OIL: powder blue with an orange band, and the orange disc of the oil firm
    blue, orange, navy = (138, 192, 226), (240, 112, 30), (18, 38, 92)
    w = Wrap(blue)
    w.side([(-2.7, 0.52), (2.7, 0.60), (2.7, 0.80), (-2.7, 0.72)], orange)
    w.side([(-2.7, LOW), (-2.7, 0.40), (2.7, 0.40), (2.7, LOW)], navy)
    w.disc(-0.28, 0.80, 0.27, orange)
    w.disc(-0.28, 0.80, 0.235, WHITE)
    w.disc(-0.28, 0.80, 0.215, orange)
    w.write(-0.28, 0.80, "GULP", 0.15, navy, weight=900)
    w.write(0.85, 0.94, "GULP OIL", 0.11, navy, weight=900)
    w.write(0.85, 0.86, "it goes down smooth", 0.045, navy, weight=500)
    w.disc(1.9, 0.66, 0.16, WHITE)
    w.write(1.9, 0.66, "35", 0.17, BLACK)
    w.sticker(-1.6, 0.47, 0.40, 0.08, WHITE, "LE MANZ 24H", navy)
    w.disc_above(-1.65, 0, 0.36, orange)
    w.write_above(-1.65, 0, "GULP", 0.26, navy, True)
    w.above([(-0.6, 0.0), (-0.6, 0.18), (2.7, 0.18), (2.7, 0.0)], orange)
    w.disc_above(0.6, 0, 0.30, WHITE)
    w.write_above(0.6, 0, "35", 0.36, BLACK)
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
    # RED MULE: the energy drink that gives you hooves
    navy, silver, sun, red = (14, 24, 70), (172, 176, 184), (250, 196, 10), (214, 20, 46)
    w = Wrap(navy)
    w.side([(-2.7, LOW), (-2.7, 0.50), (2.7, 0.62), (2.7, LOW)], silver)
    w.side([(-2.7, 0.50), (-2.7, 0.53), (2.7, 0.65), (2.7, 0.62)], red)
    w.disc(0.20, 0.86, 0.20, sun)
    for dz in (-0.42, 0.42):                                     # a mule at each side of the sun, kicking
        k = 1 if dz > 0 else -1
        w.side([(0.20 + dz - 0.17 * k, 0.74), (0.20 + dz + 0.13 * k, 0.74), (0.20 + dz + 0.10 * k, 0.90), (0.20 + dz + 0.20 * k, 0.97),
                (0.20 + dz + 0.12 * k, 1.00), (0.20 + dz - 0.05 * k, 0.90), (0.20 + dz - 0.22 * k, 0.92), (0.20 + dz - 0.18 * k, 0.84)], red)
    w.write(0.20, 0.47, "RED MULE", 0.12, red, weight=900)
    w.write(0.20, 0.375, "gives you hooves", 0.045, navy, weight=600)
    w.write(-1.75, 0.78, "70", 0.24, sun)
    w.write(1.85, 0.80, "contains: mule", 0.035, silver, weight=400)
    w.above([(-2.7, 0), (-2.7, 0.58), (-0.8, 0.50), (-0.8, 0)], silver)
    w.disc_above(-1.75, 0, 0.30, sun)
    w.write_above(0.9, 0, "RED MULE", 0.26, red, False, 900)
    w.save("dodge_challenger")


def evoque():
    # HARROTS: the department store's green and gold, for the drive to the country house
    green, gold = (0, 70, 42), (200, 164, 78)
    w = Wrap(green)
    for y in (0.46, 0.50):
        w.side([(-2.7, y), (2.7, y), (2.7, y + 0.012), (-2.7, y + 0.012)], gold)
    w.write(-0.10, 0.80, "Harrots", 0.26, gold, weight=600, upright=True)
    w.write(-0.10, 0.62, "KNIGHTSBRIDGE-ISH  ·  SINCE 1849", 0.05, gold, weight=500, upright=True)
    w.write(1.45, 0.70, "By appointment to nobody in particular", 0.035, gold, weight=400, upright=True)
    w.disc(1.45, 1.00, 0.15, gold)
    w.write(1.45, 1.00, "21", 0.17, green, upright=True)
    w.above([(-2.7, 0.0), (-2.7, 0.02), (2.7, 0.02), (2.7, 0.0)], gold)
    w.write_above(0.9, 0, "Harrots", 0.42, gold, False, 600)
    w.write_above(-1.8, 0, "21", 0.30, gold, True)
    w.save("range_rover_evoque")


def raptor():
    # MONSTRO ENERGY: black, with the green claw marks torn down the side
    black, green = (14, 14, 15), (128, 222, 0)
    w = Wrap(black)
    for k in range(3):                                           # three jagged claw marks
        z = -0.55 + k * 0.22
        w.side([(z, 1.30), (z + 0.07, 1.30), (z + 0.03, 1.05), (z + 0.09, 0.98), (z + 0.02, 0.70), (z + 0.06, 0.62),
                (z - 0.02, 0.40), (z - 0.01, 0.66), (z - 0.06, 0.74), (z - 0.01, 1.00), (z - 0.06, 1.06)], green)
    w.write(0.95, 0.95, "MONSTRO", 0.20, green, weight=900, width=80)
    w.write(0.95, 0.80, "ENERGY", 0.09, WHITE, weight=800)
    w.write(0.95, 0.70, "unleash the beast-ish", 0.045, (170, 170, 170), weight=500)
    w.sticker(-1.65, 0.62, 0.44, 0.09, green, "OFF-ROAD TEAM", black, weight=900)
    w.disc(-1.65, 0.95, 0.18, WHITE)
    w.write(-1.65, 0.95, "84", 0.21, black)
    for k in range(3):
        x = -0.30 + k * 0.30
        w.above([(-1.6, x), (-1.6, x + 0.09), (1.8, x + 0.03), (1.8, x - 0.03)], green, False)
    w.write_above(2.1, 0, "84", 0.5, WHITE, True)
    w.save("ford_raptor_r")


def smart():
    # IKEYA: the flat-pack shop, blue with the yellow name; some assembly required
    blue, yellow = (0, 81, 186), (255, 218, 26)
    w = Wrap(blue)
    w.side([(-0.75, 0.62), (0.45, 0.62), (0.45, 0.98), (-0.75, 0.98)], yellow)
    w.write(-0.15, 0.80, "IKEYA", 0.24, blue, weight=900, upright=True)
    w.write(-0.15, 0.53, "some assembly required", 0.05, yellow, weight=700, upright=True)
    w.side([(0.75, 0.75), (1.15, 0.75), (1.15, 0.79), (0.79, 0.79), (0.79, 0.95), (0.75, 0.95)], yellow)   # an allen key
    w.write(-0.15, 1.08, "TINYMÖBEL", 0.05, yellow, weight=600, upright=True)
    w.disc(-1.25, 0.80, 0.15, yellow)
    w.write(-1.25, 0.80, "3", 0.2, blue)
    w.above([(-0.6, -0.45), (0.6, -0.45), (0.6, 0.45), (-0.6, 0.45)], yellow, False)
    w.write_above(0.0, 0, "IKEYA", 0.30, blue, False, 900)
    w.save("smart_fortwo")


def twingo():
    # LE CROISSANT: the bakery round the corner, fresh every lap
    cream, brown, crust = (240, 222, 180), (96, 52, 20), (206, 140, 56)
    w = Wrap(cream)
    w.side([(-2.7, LOW), (-2.7, 0.46), (2.7, 0.46), (2.7, LOW)], brown)
    for k in range(5):                                           # a croissant, in five rounded pieces
        w.disc(0.95 + (k - 2) * 0.09, 0.84 + abs(k - 2) * -0.03, 0.075 - abs(k - 2) * 0.012, crust)
    w.write(-0.25, 0.86, "LE CROISSANT", 0.15, brown, weight=800, upright=True)
    w.write(-0.25, 0.73, "BOULANGERIE · LIVRAISON", 0.05, brown, weight=600, upright=True)
    w.write(-0.25, 0.63, "fresh every lap", 0.05, crust, weight=500)
    w.side([(-1.9, 0.56), (1.6, 0.56), (1.6, 0.58), (-1.9, 0.58)], crust)
    w.disc(1.85, 0.75, 0.13, brown)
    w.write(1.85, 0.75, "58", 0.15, cream)
    w.above([(0.10, 0), (0.06, 1.1), (2.7, 1.1), (2.7, 0)], brown)
    w.write_above(1.1, 0, "LE CROISSANT", 0.17, cream)
    w.save("renault_twingo")


def aventador():
    # CASTROIL: the oil firm's green and red swoosh on white
    green, red = (0, 136, 72), (218, 22, 40)
    w = Wrap(WHITE)
    w.side([(-2.7, LOW), (-2.7, 0.42), (-0.4, 0.38), (1.0, 0.62), (2.7, 1.0), (2.7, LOW)], green)
    w.side([(-2.7, 0.42), (-2.7, 0.47), (-0.4, 0.43), (1.0, 0.67), (2.7, 1.05), (2.7, 1.0), (1.0, 0.62), (-0.4, 0.38)], red)
    w.write(-0.35, 0.66, "CASTROIL", 0.14, green, weight=900)
    w.write(-0.35, 0.56, "liquid engineering-ish", 0.045, red, weight=600)
    w.disc(1.9, 0.62, 0.15, WHITE)
    w.write(1.9, 0.62, "63", 0.18, BLACK)
    w.sticker(-1.6, 0.58, 0.34, 0.07, BLACK, "PIRELLO", (250, 210, 0), weight=900)
    w.above([(-2.7, 0.0), (-2.7, 0.16), (2.7, 0.30), (2.7, 0)], green)
    w.above([(-2.7, 0.22), (-2.7, 0.27), (2.7, 0.43), (2.7, 0.37)], red)
    w.write_above(-0.05, 0, "63", 0.42, BLACK)
    w.save("lamborghini_aventador")


def mx5():
    # SAKURA SUSHI BAR: cherry blossom along the sills
    navy, pink, petal = (16, 34, 78), (236, 120, 160), (250, 196, 214)
    w = Wrap(WHITE)
    w.side([(-2.7, LOW), (-2.7, 0.46), (2.7, 0.46), (2.7, LOW)], navy)
    for k, z in enumerate((-1.6, -1.05, -0.4, 0.5, 1.2, 1.85)):   # blossoms: five petals round a darker heart
        y = 0.56 if k % 2 else 0.50
        for a in range(5):
            ang = math.radians(a * 72 + k * 20)
            w.disc(z + math.cos(ang) * 0.045, y + math.sin(ang) * 0.045, 0.035, petal)
        w.disc(z, y, 0.022, pink)
    w.write(0.05, 0.80, "SAKURA SUSHI BAR", 0.11, navy, weight=800, upright=True)
    w.write(0.05, 0.70, "open till late  ·  lap three counts as dinner", 0.04, pink, weight=600)
    w.disc(-1.25, 0.76, 0.13, pink)
    w.write(-1.25, 0.76, "89", 0.15, WHITE)
    w.above([(-2.7, 0.14), (-2.7, 0.42), (2.7, 0.42), (2.7, 0.14)], navy)
    w.write_above(1.62, 0, "SAKURA", 0.12, navy, True)
    w.save("mazda_mx5")


def daf():
    # GHL: the yellow parcel firm with the red name and the speed lines; excellence, simply delayed
    yellow, red = (252, 204, 0), (212, 6, 18)
    w = Wrap(yellow, 1.75)
    w.side([(-3.2, LOW), (-3.2, 0.55), (-1.0, 0.55), (-1.0, LOW)], red)
    w.write(-2.12, 1.63, "GHL", 0.32, red, weight=900, width=110)
    w.lines(-2.62, -1.62, 1.33, 0.045, 3, 0.025, red, 0.03)      # the speed lines under the name
    w.write(-2.12, 1.86, "EXPRESS  ·  Excellence. Simply delayed.", 0.045, red, weight=700)
    w.write(-2.12, 0.40, "parcels · freight · excuses", 0.05, yellow, weight=600)
    w.write(-1.50, 2.55, "07", 0.26, red)
    w.above([(-3.2, -0.7), (-3.2, 0.7), (-1.0, 0.7), (-1.0, -0.7)], yellow, False)
    w.write_above(-2.1, 0, "GHL", 0.6, red, True, 900)
    w.save("daf_cf")


def lct():
    # FedUp: purple and orange on white; the ground service that gets there, eventually
    purple, orange, grey = (77, 20, 140), (255, 102, 0), (120, 120, 124)
    w = Wrap(WHITE, 1.6)
    w.words(1.35, 2.05, [("Fed", purple), ("Up", orange)], 1.05, 900)
    w.write(2.25, 1.35, "Ground", 0.28, grey, weight=700)
    w.write(1.35, 1.02, "Whatever. It gets there.", 0.16, purple, weight=600)
    w.side([(-0.3, LOW), (3.4, LOW), (3.4, 0.62), (-0.3, 0.62)], purple)
    w.write(1.55, 0.36, "1-800-FED-UPPP  ·  we'll call you back (no)", 0.09, WHITE, weight=600)
    w.side([(-0.15, 2.7), (0.45, 2.7), (0.45, 3.0), (-0.15, 3.0)], orange)
    w.write(0.15, 2.85, "No. 24", 0.12, WHITE)
    w.words(-2.1, 1.05, [("Fed", purple), ("Up", orange)], 0.30, 900)
    w.above([(-1.0, -1.2), (3.4, -1.2), (3.4, 1.2), (-1.0, 1.2)], WHITE, False)
    w.write_above(1.4, 0, "FedUp", 1.0, purple)
    w.save("lct_3000")


os.makedirs("liveries/wraps", exist_ok=True)
for draw in (porsche, golf, tucson, s500, zafira, challenger, evoque, raptor, smart, twingo, aventador, mx5, daf, lct):
    if len(sys.argv) < 2 or draw.__name__ in sys.argv[1:]:
        draw()
