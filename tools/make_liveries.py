#!/usr/bin/env python3
"""Recolours the race liveries that come with the DTM models: the base colour changes, logos and numbers stay.
Also the derby car (its rust stays) and the bus (its windows stay). Run it in the project folder; it writes
liveries/*.webp. Needs Pillow, and numpy for those two. With names behind it, only those: c_dtm, astra_dtm, derby, bus."""
import io
import json
import os
import struct
import sys
from PIL import Image, ImageChops

SIZE = 2048
# car: [model file, material of the body, its base colour, {name: colour}]
JOBS = {
    "c_dtm": ["models/cars/mercedes_c_dtm/mercedes_c_dtm.glb", "Material_169.001", (140, 140, 140),
              {"silver": (150, 154, 160), "white": (236, 236, 232), "blue": (22, 74, 150), "yellow": (236, 176, 14)}],
    "astra_dtm": ["models/cars/opel_astra_dtm/opel_astra_dtm.glb", "40239faces", (248, 176, 45),
                  {"white": (236, 236, 232), "silver": (132, 137, 144), "red": (196, 22, 24), "blue": (40, 108, 190)}],
}


def body_picture(path, material):
    data = open(path, "rb").read()
    n = struct.unpack("<I", data[12:16])[0]
    g, blob = json.loads(data[20:20 + n]), data[28 + n:]
    m = next(m for m in g["materials"] if m["name"] == material or (material != "Material_169.001" and material in m["name"]))
    tex = g["textures"][m["pbrMetallicRoughness"]["baseColorTexture"]["index"]]
    v = g["bufferViews"][g["images"][tex["source"]]["bufferView"]]
    start = v.get("byteOffset", 0)
    return Image.open(io.BytesIO(blob[start:start + v["byteLength"]])).convert("RGB").resize((SIZE, SIZE), Image.LANCZOS)


def recolour(img, base, colour):
    h, s, v = img.convert("HSV").split()
    bh, bs, bv = Image.new("RGB", (1, 1), base).convert("HSV").getpixel((0, 0))
    bright = v.point(lambda x: min(255, round(x * 255 / bv)))
    flat = Image.merge("RGB", [bright.point(lambda x, c=c: x * c // 255) for c in colour])
    if bs > 60:      # a coloured base: near its hue, and the paler the pixel, the more it was mixed with white
        mask = h.point(lambda x: 255 if abs(x - bh) < 9 else 0)
        mask = ImageChops.multiply(mask, s.point(lambda x: min(255, round(x * 255 / bs))))
        white = Image.merge("RGB", [v] * 3)
        near = h.point(lambda x: 255 if abs(x - bh) < 9 else 0)
        return Image.composite(Image.composite(flat, white, mask), img, near)
    grey = s.point(lambda x: 255 if x < 45 else 0)      # a grey base: neither coloured, nor black, nor white
    mid = v.point(lambda x: 255 if bv * 0.6 < x < min(bv * 1.45, 215) else 0)
    return Image.composite(flat, img, ImageChops.multiply(grey, mid))


# name: (body, flames) and (yellow parts, blue parts, white parts)
DERBY = {"toxic": ((30, 32, 34), (112, 210, 30)), "ghost": ((206, 204, 194), (30, 30, 32)), "wasp": ((214, 150, 14), (24, 24, 26)),
         "blood": ((120, 14, 12), (226, 220, 206)), "blue": ((22, 62, 128), (226, 226, 220))}
BUS = {"red": ((232, 226, 206), (112, 8, 12), (186, 18, 22)), "night": ((214, 170, 60), (8, 10, 18), (22, 28, 48)),
       "green": ((190, 214, 40), (16, 74, 34), (238, 240, 232)), "sunset": ((250, 176, 30), (96, 20, 60), (226, 84, 20))}


def whole_picture(path, material, mode):
    data = open(path, "rb").read()
    n = struct.unpack("<I", data[12:16])[0]
    g, blob = json.loads(data[20:20 + n]), data[28 + n:]
    m = next(m for m in g["materials"] if m["name"] == material)
    v = g["bufferViews"][g["images"][g["textures"][m["pbrMetallicRoughness"]["baseColorTexture"]["index"]]["source"]]["bufferView"]]
    return Image.open(io.BytesIO(blob[v["byteOffset"]:v["byteOffset"] + v["byteLength"]])).convert(mode)


def derby():
    import numpy as np
    a = np.asarray(whole_picture("models/cars/derby_car/derby_car.glb", "Body", "RGB")).astype(float)
    low, high = a.min(2), a.max(2)
    strong = (high - low) / np.maximum(high, 1)
    flame = np.clip((high - 165) / 30, 0, 1) * np.clip((strong - 0.35) / 0.1, 0, 1)
    plain = np.clip((0.40 - strong) / 0.16, 0, 1) * (1 - flame)          # what is left is rust
    for name, (body, fire) in DERBY.items():
        shade = np.clip(a.mean(2) / 44, 0.55, 1.3)[..., None]
        out = a * (1 - plain - flame)[..., None] + np.array(body) * shade * plain[..., None] + np.array(fire) * (high / 225)[..., None] * flame[..., None]
        Image.fromarray(np.clip(out, 0, 255).astype("uint8")).save("liveries/derby_%s.webp" % name, quality=90)


def bus():
    import numpy as np
    img = whole_picture("models/cars/scania_bus/scania_bus.glb", "Body", "RGBA")
    a = np.asarray(img).astype(float)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    yellow = np.clip((np.minimum(r, g) - b - 60) / 100, 0, 1) * (g > 0.72 * r)
    blue = np.clip((b - np.maximum(r, g) - 25) / 50, 0, 1) * (g < 0.62 * b)
    white = np.clip((a[..., :3].min(2) - 200) / 30, 0, 1)
    rows, columns = np.mgrid[:a.shape[0], :a.shape[1]]
    white *= ~((rows > 1380) & (columns < 640) & (rows < 1800))          # the lettering and lamps on the nose stay white
    white *= ~((rows > 1480) & (columns > 1530))                         # and the signs on the tail
    for name, colours in BUS.items():
        out = a[..., :3].copy()
        for mask, colour, full in ((yellow, colours[0], 255), (blue, colours[1], 140), (white, colours[2], 245)):
            value = (a[..., :3].max(2) / full)[..., None]
            out = out * (1 - mask[..., None]) + np.array(colour) * np.clip(value, 0, 1.1) * mask[..., None]
        done = Image.fromarray(np.clip(out, 0, 255).astype("uint8")).convert("RGBA")
        done.putalpha(img.getchannel("A"))
        done.save("liveries/bus_%s.webp" % name, quality=90)


os.makedirs("liveries", exist_ok=True)
wanted = sys.argv[1:] or [*JOBS, "derby", "bus"]
for car, (path, material, base, colours) in JOBS.items():
    if car in wanted:
        img = body_picture(path, material)
        for name, colour in colours.items():
            recolour(img, base, colour).save("liveries/%s_%s.webp" % (car, name), quality=90)
if "derby" in wanted:
    derby()
if "bus" in wanted:
    bus()
