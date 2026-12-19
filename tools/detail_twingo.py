"""Finishes the plain Twingo model for tools/prepare_cars.py: see-through windows with a coloured cabin behind
them, tyres with tread, drawn lamps under clear lenses, readable number plates and the small parts it had none of.
Positions are in metres as the car stands in the game: x to the side, y up, the nose at -z. Needs Pillow."""
import io, math, struct
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

# The colours are as on a screen; the file wants them linear.
# material in the download -> (name, colour with opacity, metallic, roughness)
LOOK = {
    "object_15": ("Paint", (0.02, 0.1, 0.4, 1), 0.0, 0.3), "object_17": ("Paint", (0.02, 0.1, 0.4, 1), 0.0, 0.3),
    "object_1": ("Rim", (0.68, 0.69, 0.71, 1), 0.85, 0.3), "object_11": ("Glass", (0.02, 0.025, 0.03, 0.58), 0.0, 0.03),
    "object_4": ("Seal", (0.05, 0.05, 0.052, 1), 0.0, 0.55), "object_16": ("Trim", (0.13, 0.132, 0.138, 1), 0.0, 0.5),
    "object_19": ("Dark_Trim", (0.07, 0.07, 0.075, 1), 0.2, 0.25), "object_12": ("Badge", (0.55, 0.56, 0.58, 1), 1.0, 0.2),
    "object_9": ("Opening", (0.006, 0.006, 0.006, 1), 0.0, 0.9), "object_14": ("Underside", (0.01, 0.01, 0.01, 1), 0.0, 0.9),
    "object_10": ("Grille_Bars", (0.02, 0.02, 0.02, 1), 0.0, 0.5), "object_3": ("Seal2", (0.05, 0.05, 0.052, 1), 0.0, 0.55),
    "object_2": ("Seal3", (0.05, 0.05, 0.052, 1), 0.0, 0.55),
    "object_5": ("Cabin_Seats", (0.16, 0.19, 0.28, 1), 0.0, 0.9), "object_6": ("Cabin_Tub", (0.12, 0.12, 0.125, 1), 0.0, 0.85),
    "object_7": ("Cabin_Dash", (0.09, 0.09, 0.095, 1), 0.0, 0.6), "object_8": ("Cabin_Tunnel", (0.1, 0.1, 0.105, 1), 0.0, 0.85),
}
SIZE = 1024
HEAD, TURN, TAIL = (8, 8, 520, 328), (8, 340, 520, 470), (536, 8, 1016, 328)       # places in the drawn picture
PLATES = {-1: (8, 500, 520, 610), 1: (8, 630, 520, 740)}                           # front, rear


def picture():
    """Headlamp, front indicator, tail lamp and the two plates, drawn twice as large and made smaller."""
    k = 2
    im = Image.new("RGB", (SIZE * k, SIZE * k), (10, 10, 11))

    def part(box, draw):
        w, h = (box[2] - box[0]) * k, (box[3] - box[1]) * k
        p = Image.new("RGB", (w, h))
        draw(p, ImageDraw.Draw(p), w, h)
        im.paste(p, (box[0] * k, box[1] * k))

    def glow(p, x, y, rx, ry, colour, inner=0.0, power=1.6):
        """A soft round light spot, brightest in the middle."""
        m = Image.new("L", p.size, 0)
        d = ImageDraw.Draw(m)
        for i in range(60):
            t = 1 - i / 60
            d.ellipse([x - rx * t, y - ry * t, x + rx * t, y + ry * t], fill=round(255 * (inner + (1 - inner) * (1 - t) ** power)))
        p.paste(Image.new("RGB", p.size, colour), (0, 0), m)

    def ribs(p, step, strength, across=True):
        m = Image.new("L", p.size)
        d = ImageDraw.Draw(m)
        for i in range(p.width if across else p.height):
            v = round(255 - strength * (0.5 + 0.5 * math.cos(math.tau * i / step)))
            d.line((i, 0, i, p.height) if across else (0, i, p.width, i), fill=v)
        p.paste(ImageChops.multiply(p, Image.merge("RGB", [m] * 3)))

    def head(p, d, w, h):
        for y in range(h):      # the bowl: lighter at the top and bottom edge, as chrome mirrors the sky and road
            v = 70 + 90 * abs(y / h - 0.5) * 2
            d.line((0, y, w, y), fill=(round(v), round(v * 1.02), round(v * 1.07)))
        glow(p, w * 0.46, h * 0.52, w * 0.42, h * 0.60, (205, 212, 222), 0.05, 1.1)
        d.ellipse([w * 0.46 - h * .30, h * .22, w * 0.46 + h * .30, h * .82], outline=(70, 74, 80), width=7)
        ribs(p, 30, 60)
        glow(p, w * 0.46, h * 0.52, h * 0.20, h * 0.20, (255, 252, 240), 0.1, 0.8)
        d.ellipse([w * 0.46 - 26, h * .52 - 26, w * 0.46 + 26, h * .52 + 26], fill=(250, 250, 244), outline=(60, 62, 66), width=6)
        glow(p, w * 0.86, h * 0.60, h * 0.15, h * 0.15, (235, 238, 240), 0.2, 0.9)     # the side light
        d.rectangle([0, 0, w - 1, h - 1], outline=(28, 29, 31), width=16)

    def turn(p, d, w, h):
        p.paste((176, 70, 4), (0, 0, w, h))
        glow(p, w * 0.5, h * 0.5, w * 0.4, h * 0.6, (255, 150, 30), 0.0, 1.0)
        ribs(p, 22, 70)
        d.rectangle([0, 0, w - 1, h - 1], outline=(60, 22, 2), width=10)

    def tail(p, d, w, h):
        p.paste((120, 4, 6), (0, 0, w, h))
        glow(p, w * 0.45, h * 0.28, w * 0.5, h * 0.34, (215, 14, 12), 0.0, 0.9)
        glow(p, w * 0.45, h * 0.80, w * 0.5, h * 0.26, (190, 10, 10), 0.0, 0.9)
        ribs(p, 14, 46)
        ribs(p, 14, 46, False)
        d.rounded_rectangle([w * .05, h * .44, w * .93, h * .64], 40, fill=(70, 4, 4))
        amber = Image.new("RGB", (round(w * .42), round(h * .16)), (200, 84, 6))
        glow(amber, amber.width / 2, amber.height / 2, amber.width * .5, amber.height * .7, (255, 160, 40))
        ribs(amber, 16, 60)
        clear = Image.new("RGB", (round(w * .36), round(h * .16)), (150, 154, 160))
        glow(clear, clear.width / 2, clear.height / 2, clear.width * .5, clear.height * .7, (240, 243, 246))
        ribs(clear, 16, 70)
        p.paste(amber, (round(w * .07), round(h * .46)))
        p.paste(clear, (round(w * .54), round(h * .46)))
        d.rectangle([0, 0, w - 1, h - 1], outline=(38, 2, 3), width=12)

    def plate(base):
        def draw(p, d, w, h):
            d.rectangle([0, 0, w, h], fill=base)
            d.rectangle([0, 0, w * .10, h], fill=(12, 48, 150))
            for i in range(12):
                x, y = w * .05 + 26 * math.sin(i * math.tau / 12), h * .34 - 26 * math.cos(i * math.tau / 12)
                d.ellipse([x - 4, y - 4, x + 4, y + 4], fill=(240, 205, 40))
            small, big = (ImageFont.truetype("fonts/Saira-Italic.ttf", s) for s in (50, 158))
            big.set_variation_by_axes([700] if len(big.get_variation_axes()) == 1 else [700, 100])
            d.text((w * .05, h * .77), "F", font=small, fill="white", anchor="mm")
            d.text((w * .55, h * .5), "1758 RL 78", font=big, fill=(14, 14, 16), anchor="mm")
            d.rectangle([0, 0, w - 1, h - 1], outline=(20, 20, 22), width=8)
        return draw

    part(HEAD, head), part(TURN, turn), part(TAIL, tail)
    part(PLATES[-1], plate((226, 228, 230))), part(PLATES[1], plate((226, 180, 30)))
    out = io.BytesIO()
    im.resize((SIZE, SIZE), Image.LANCZOS).filter(ImageFilter.UnsharpMask(1.5, 60)).save(out, "PNG", optimize=True)
    return out.getvalue()


def linear(colour):
    return [c ** 2.2 for c in colour[:3]] + [colour[3]]


def unit(v):
    n = math.sqrt(sum(c * c for c in v)) or 1.0
    return tuple(c / n for c in v)


class Part:
    """Points, directions and picture places of one new mesh."""
    def __init__(self, material):
        self.material, self.p, self.n, self.uv, self.i = material, [], [], [], []

    def add(self, p, n, uv=(0, 0)):
        self.p.append(p), self.n.append(unit(n)), self.uv.append(uv)
        return len(self.p) - 1

    def lathe(self, at, axis, profile, steps=40):
        """A round part: profile points (along the axis, radius), with hard edges between them. axis 0 = x, 2 = z."""
        def place(a, r, t):
            c, s = r * math.cos(t), r * math.sin(t)
            return (at[0] + a, at[1] + c, at[2] + s) if axis == 0 else (at[0] + s, at[1] + c, at[2] + a)
        for (a0, r0), (a1, r1) in zip(profile, profile[1:]):
            row = []
            for k in range(steps + 1):
                t = math.tau * k / steps
                n = [0, 0, 0]
                n[axis] = -(r1 - r0)
                c, s = (a1 - a0) * math.cos(t), (a1 - a0) * math.sin(t)
                n[1] = c
                n[2 if axis == 0 else 0] = s
                row.append((self.add(place(a0, r0, t), n), self.add(place(a1, r1, t), n)))
            for (a, b), (c, d) in zip(row, row[1:]):
                self.i += [a, b, c, c, b, d] if axis == 0 else [a, c, b, c, d, b]

    def blob(self, at, size, steps=12):
        """A flattened ball, for small lamps."""
        rows = []
        for i in range(steps // 2 + 1):
            a = math.pi * i / (steps // 2)
            row = []
            for k in range(steps + 1):
                t = math.tau * k / steps
                n = (math.sin(a) * math.cos(t), math.cos(a), math.sin(a) * math.sin(t))
                row.append(self.add(tuple(at[c] + n[c] * size[c] for c in range(3)), [n[c] / size[c] for c in range(3)]))
            rows.append(row)
        for r, q in zip(rows, rows[1:]):
            for k in range(steps):
                self.i += [r[k], r[k + 1], q[k], r[k + 1], q[k + 1], q[k]]


def tyre(x, y, z, radius, width, out):
    """Three grooves round the tread, and a rounded shoulder. `out` is the side that shows: -1 or 1."""
    t = Part("Tyre")
    w = width / 2
    rim = radius * 0.79
    profile = [(-w * .86, rim), (-w, radius * .87), (-w * .97, radius * .94), (-w * .84, radius * .985)]
    for c in (-.45, 0.0, .45):
        profile += [(w * (c - .07), radius), (w * (c - .05), radius - .008), (w * (c + .05), radius - .008), (w * (c + .07), radius)]
    profile += [(w * .84, radius * .985), (w * .97, radius * .94), (w, radius * .87), (w * .86, rim)]
    t.lathe((x, y, z), 0, profile, 56)
    # A raised ring and blocks on the shoulder catch the light
    for r in (.83, .90):
        t.lathe((x, y, z), 0, sorted([(out * w * .955, radius * (r - .006)), (out * w * 1.012, radius * r), (out * w * .955, radius * (r + .006))],
                key=lambda q: q[1] * out, reverse=out > 0), 56)
    for k in range(56):
        a = math.tau * k / 56
        for s in (-1, 1):
            n = (0, math.cos(a), math.sin(a))
            side = (0, -math.sin(a), math.cos(a))
            c = []
            for along, r in ((.62, 1.0), (.90, .975)):
                for e in (-.009, .009):
                    c.append(t.add((x + s * w * along, y + n[1] * radius * (r + .006) + side[1] * e, z + n[2] * radius * (r + .006) + side[2] * e),
                            (s * .3, n[1], n[2])))
            a0, b0, a1, b1 = c
            t.i += [a0, b0, a1, b0, b1, a1, a0, a1, b0, b0, a1, b1]
    return t


def finish(j, blob, tools):
    """`tools` is prepare_cars.py. Returns the new binary part; j is changed."""
    blob = bytearray(blob)
    mats = j["materials"]
    names = [m["name"] for m in mats]
    for m in mats:
        if m["name"] in LOOK:
            name, colour, metal, rough = LOOK[m["name"]]
            m.clear()
            m.update(name=name, doubleSided=name != "Paint", pbrMetallicRoughness={"baseColorFactor": linear(colour), "metallicFactor": metal, "roughnessFactor": rough})
            if colour[3] < 1:
                m["alphaMode"] = "BLEND"

    def view(data):
        while len(blob) % 4:
            blob.append(0)
        j["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data)})
        blob.extend(data)
        return len(j["bufferViews"]) - 1

    def accessor(rows, kind, box=False):
        flat = [c for r in rows for c in r]
        a = {"bufferView": view(struct.pack("<%df" % len(flat), *flat)), "componentType": 5126, "count": len(rows), "type": kind}
        if box:
            a["min"], a["max"] = [min(r[k] for r in rows) for k in range(3)], [max(r[k] for r in rows) for k in range(3)]
        j["accessors"].append(a)
        return len(j["accessors"]) - 1

    def material(name, colour=(1, 1, 1, 1), metal=0.0, rough=0.5, texture=None):
        pbr = {"baseColorFactor": linear(colour), "metallicFactor": metal, "roughnessFactor": rough}
        if texture is not None:
            pbr["baseColorTexture"] = {"index": texture}
        mats.append({"name": name, "doubleSided": True, "pbrMetallicRoughness": pbr, **({"alphaMode": "BLEND"} if colour[3] < 1 else {})})

    j["images"].append({"mimeType": "image/png", "bufferView": view(picture())})
    j["textures"].append({"source": len(j["images"]) - 1})
    drawn = len(j["textures"]) - 1
    for n in ("Lamps_Front", "Lamps_Rear", "Indicators", "Plates"):
        material(n, rough=0.25, texture=drawn)
    material("Lens", (0.75, 0.8, 0.85, 0.10), 0.0, 0.02)
    material("Tyre", (0.085, 0.085, 0.088, 1), 0.0, 0.82)
    material("Brake_High", (0.55, 0.03, 0.03, 1), 0.0, 0.15)
    material("Amber", (0.9, 0.42, 0.04, 1), 0.0, 0.12)
    material("Chrome", (0.78, 0.79, 0.81, 1), 1.0, 0.18)
    material("Fog_Lamp", (0.55, 0.58, 0.62, 1), 0.7, 0.12)
    number = {m["name"]: i for i, m in enumerate(mats)}

    def floats(p, what, size):
        a = j["accessors"][p["attributes"][what]]
        v = j["bufferViews"][a["bufferView"]]
        at, step = v.get("byteOffset", 0) + a.get("byteOffset", 0), v.get("byteStride", 4 * size)
        return [struct.unpack_from("<%df" % size, blob, at + i * step) for i in range(a["count"])]

    parts, faces, wheels = [], [], []
    for mesh, m in tools.places(j):
        world = lambda q, o=1: tuple(m[r] * q[0] + m[4 + r] * q[1] + m[8 + r] * q[2] + m[12 + r] * o for r in range(3))
        for p in list(j["meshes"][mesh]["primitives"]):
            was = names[p["material"]]
            pts = [world(q) for q in floats(p, "POSITION", 3)]
            idx = tools.indices(j, blob, p)
            if was in ("object_15", "object_16"):
                faces += [(pts[idx[i]], pts[idx[i + 1]], pts[idx[i + 2]]) for i in range(0, len(idx), 3)]
            if was == "object_0":           # the old tyres: only their places are kept
                for sx in (-1, 1):
                    for sz in (-1, 1):
                        q = [v for v in pts if v[0] * sx > 0 and v[2] * sz > 0]
                        box = [(min(v[k] for v in q), max(v[k] for v in q)) for k in range(3)]
                        wheels.append([sum(b) / 2 for b in box] + [(box[1][1] - box[1][0]) / 2, box[0][1] - box[0][0], sx])
                j["meshes"][mesh]["primitives"].remove(p)
            if was != "object_18":
                continue
            nor = [unit(world(q, 0)) for q in floats(p, "NORMAL", 3)]
            made = {n: Part(n) for n in ("Lamps_Front", "Lamps_Rear", "Indicators", "Plates", "Lens")}
            for i in range(0, len(idx), 3):
                tri = idx[i:i + 3]
                c = [sum(pts[v][k] for v in tri) / 3 for k in range(3)]
                kind = "Plates" if abs(c[0]) < .3 else "Lamps_Rear" if c[2] > 0 else "Indicators" if c[1] < .595 else "Lamps_Front"
                for v in tri:
                    x, y, z = pts[v]
                    if kind == "Plates":
                        s = -1 if z < 0 else 1
                        box, u, w = PLATES[s], (x * s + .265) / .53, ((.46 if s < 0 else .72) - y) / .11
                    elif kind == "Lamps_Rear":
                        box, u, w = TAIL, (abs(x) - .52 + 1.55 - z) / .39, (.86 - y) / .21
                    else:
                        box = HEAD if kind == "Lamps_Front" else TURN
                        u, w = (abs(x) - .39) / .21, ((.73 - y) / .13 if kind == "Lamps_Front" else (.59 - y) / .05)
                    u, w = min(max(u, .003), .997), min(max(w, .003), .997)
                    at = ((box[0] + u * (box[2] - box[0])) / SIZE, (box[1] + w * (box[3] - box[1])) / SIZE)
                    made[kind].i.append(made[kind].add(pts[v], nor[v], at))
                    if kind != "Plates":
                        made["Lens"].i.append(made["Lens"].add(tuple(pts[v][k] + nor[v][k] * .006 for k in range(3)), nor[v]))
            parts += made.values()
            j["meshes"][mesh]["primitives"].remove(p)

    def surface(x, y, way):
        """Where the bodywork is at this place, seen from the front (-1) or the rear (1)."""
        best = None
        for a, b, c in faces:
            d = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
            if abs(d) < 1e-9:
                continue
            u = ((x - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (y - a[1])) / d
            v = ((b[0] - a[0]) * (y - a[1]) - (x - a[0]) * (b[1] - a[1])) / d
            if u >= 0 and v >= 0 and u + v <= 1:
                z = a[2] + u * (b[2] - a[2]) + v * (c[2] - a[2])
                best = z if best is None or z * way > best * way else best
        return best

    for w in wheels:
        parts.append(tyre(*w[:5], w[5]))
    small = {n: Part(n) for n in ("Chrome", "Fog_Lamp", "Brake_High", "Amber")}
    for x in (-.52, .52):
        z = surface(x, .335, -1)
        small["Chrome"].lathe((x, .335, z), 2, [(.02, .052), (-.012, .052), (-.016, .046), (.0, .043)], 32)
        small["Fog_Lamp"].lathe((x, .335, z), 2, [(-.002, .044), (-.010, .030), (-.013, .0001)], 32)
    z = surface(-.38, .30, 1)
    small["Chrome"].lathe((-.38, .205, z), 2, [(-.18, .024), (.035, .024), (.037, .021), (-.10, .020)], 24)
    z = surface(0, 1.235, 1)
    small["Brake_High"].blob((0, 1.235, z + .002), (.13, .010, .010), 16)
    for x in (-1, 1):
        side = max(abs(v[0]) for f in faces for v in f if abs(v[2] + .88) < .12 and abs(v[1] - .57) < .12 and abs(v[0]) < .82)
        small["Amber"].blob((x * side, .575, -.88), (.012, .016, .034), 14)
    parts += small.values()

    roots = j["scenes"][j.get("scene", 0)]["nodes"]
    for p in parts:
        if not p.i:
            continue
        j["accessors"].append({"bufferView": view(struct.pack("<%dI" % len(p.i), *p.i)), "componentType": 5125, "count": len(p.i), "type": "SCALAR"})
        last = len(j["accessors"]) - 1
        j["meshes"].append({"name": p.material, "primitives": [{"material": number[p.material], "indices": last, "attributes": {
                "POSITION": accessor(p.p, "VEC3", True), "NORMAL": accessor(p.n, "VEC3"), "TEXCOORD_0": accessor(p.uv, "VEC2")}}]})
        j["nodes"].append({"name": p.material, "mesh": len(j["meshes"]) - 1})
        roots.append(len(j["nodes"]) - 1)
    for n in j["nodes"]:
        if "mesh" in n and not j["meshes"][n["mesh"]]["primitives"]:
            del n["mesh"]
    kept = sorted({n["mesh"] for n in j["nodes"] if "mesh" in n})
    for n in j["nodes"]:
        if "mesh" in n:
            n["mesh"] = kept.index(n["mesh"])
    j["meshes"] = [j["meshes"][i] for i in kept]
    return bytes(blob)
