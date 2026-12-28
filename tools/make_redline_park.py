#!/usr/bin/env python3
"""Makes Redline Park, the game's own circuit: models/tracks/redline_park/redline_park.glb and its racing line,
tracks/redline_park_line.gd. Run from the project folder: python3 tools/make_redline_park.py

The circuit is a smooth curve through the points of WAY (in metres), 3.6 km round, with gentle hills. Every 2 m
along it a cross-section is laid out to both sides: asphalt, kerbs where it bends, grass (gravel on the outside of
the tight bends), a low concrete wall, and ground that falls away to a flat plain under it all.
The material names are the ones the game already knows (scripts/track/track_surfaces.gd), so nothing else needs
mapping. The pictures are made here too, from noise."""
import io, json, math, os, random, struct
from PIL import Image, ImageDraw, ImageFilter

OUT = "models/tracks/redline_park/redline_park.glb"
LINE = "tracks/redline_park_line.gd"
# The way round, in metres: the start straight runs east, into a hairpin, the esses, a long right-hander, the
# chicane, the back straight west, the hairpin by the lake and the long left-handers home.
WAY = [(-300, 0), (0, 0), (300, 0), (420, 2), (475, 30), (485, 85), (445, 120), (380, 128), (300, 150), (240, 210),
       (225, 300), (275, 385), (380, 420), (470, 470), (500, 560), (455, 640), (340, 665), (240, 650), (190, 615),
       (150, 650), (100, 620), (10, 640), (-100, 690), (-230, 700), (-360, 690), (-430, 640), (-430, 580), (-380, 555),
       (-310, 545), (-260, 500), (-270, 420), (-330, 330), (-420, 250), (-460, 150), (-440, 50)]
STEP = 2.0             # metres between cross-sections
START = 175            # cross-section of the start line: 350 m into the main straight
HALF = 6.0             # half the width of the asphalt
KERB = 1.2             # width of a kerb
RUN = 10.8             # grass or gravel beyond the kerb
WALL_AT = 18.0         # metres from the middle to the wall
WALL_H = 1.1
WALL_T = 0.4
MARGIN = 1.6           # half a car and some air, from the racing line to the edge of the asphalt
EDGE = 0.4             # the painted edge line: part of the asphalt, but the line keeps off it


def spline(points, step):
    """Catmull-Rom curve through the points, evenly spaced every `step` metres."""
    n = len(points); dense = []
    for i in range(n):
        p0, p1, p2, p3 = points[i - 1], points[i], points[(i + 1) % n], points[(i + 2) % n]
        k = max(2, int(math.dist(p1, p2) / 0.5))
        for s in range(k):
            t = s / k; t2 = t * t; t3 = t2 * t
            dense.append(tuple(0.5 * (2 * p1[j] + (-p0[j] + p2[j]) * t + (2 * p0[j] - 5 * p1[j] + 4 * p2[j] - p3[j]) * t2
                                      + (-p0[j] + 3 * p1[j] - 3 * p2[j] + p3[j]) * t3) for j in range(2)))
    acc = [0.0]
    for i in range(1, len(dense) + 1):
        acc.append(acc[-1] + math.dist(dense[i - 1], dense[i % len(dense)]))
    total = acc[-1]; count = int(total / step); out = []; j = 0
    for k in range(count):
        t = k * total / count
        while acc[j + 1] < t: j += 1
        f = (t - acc[j]) / max(acc[j + 1] - acc[j], 1e-9); a = dense[j]; b = dense[(j + 1) % len(dense)]
        out.append((a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f))
    return out, total


def smooth(v, r):
    n = len(v)
    return [sum(v[(i + k) % n] for k in range(-r, r + 1)) / (2 * r + 1) for i in range(n)]


def smoothstep(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


C, LENGTH = spline(WAY, STEP)
C = C[START:] + C[:START]
N = len(C)
# Hills: a long rise and fall, with a crest on the back straight; never steeper than about 4 %
H = [4.0 * math.sin(2 * math.pi * i / N * 2 + 0.6) + 2.0 * math.sin(2 * math.pi * i / N * 5 + 1.3) for i in range(N)]
H = smooth(H, 10)
PLAIN = min(H) - 3.0
# Direction, the normal to the left, and the curvature (> 0 bends left) at every cross-section
DIR, NRM, CURV = [], [], []
for i in range(N):
    a, b = C[i - 1], C[(i + 1) % N]
    dx, dz = b[0] - a[0], b[1] - a[1]; L = math.hypot(dx, dz)
    DIR.append((dx / L, dz / L)); NRM.append((dz / L, -dx / L))
for i in range(N):
    a, b, c = C[i - 4], C[i], C[(i + 4) % N]
    cross = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
    CURV.append(2 * cross / (math.dist(a, b) * math.dist(b, c) * math.dist(a, c) + 1e-9))
CURV = smooth(CURV, 4)
# The normal to the left is (dz, -dx) in x/z, which with y up points to the inside of a bend with CURV < 0 here;
# test it once instead of trusting the sign rules
_i = max(range(N), key=lambda i: abs(CURV[i]))
_inside = (C[(_i + 12) % N][0] + C[_i - 12][0]) / 2 - C[_i][0], (C[(_i + 12) % N][1] + C[_i - 12][1]) / 2 - C[_i][1]
LEFT_IS_INSIDE_WHEN = 1 if (_inside[0] * NRM[_i][0] + _inside[1] * NRM[_i][1]) * CURV[_i] > 0 else -1
# How far the ground may reach to each side before it meets another part of the circuit
GRID = {}
for i, p in enumerate(C):
    GRID.setdefault((int(p[0] // 50), int(p[1] // 50)), []).append(i)


def reach(i, side):
    p = C[i]; best = 160.0
    for gx in range(int(p[0] // 50) - 4, int(p[0] // 50) + 5):
        for gz in range(int(p[1] // 50) - 4, int(p[1] // 50) + 5):
            for j in GRID.get((gx, gz), []):
                if min(abs(i - j), N - abs(i - j)) < 40: continue
                dx, dz = C[j][0] - p[0], C[j][1] - p[1]
                if (dx * NRM[i][0] + dz * NRM[i][1]) * side <= 0: continue
                best = min(best, math.hypot(dx, dz))
    return max(WALL_AT + 8.0, min(80.0, best / 2 - 2.0))


REACH = {s: smooth([reach(i, s) for i in range(N)], 6) for s in (1, -1)}


def corner(i, side):
    """0 none, 1 kerb, 2 kerb and gravel beyond, for this side of cross-section i."""
    k = max(abs(CURV[(i + d) % N]) for d in range(-8, 9))
    if k < 1 / 160: return 0
    inside = (CURV[i] * LEFT_IS_INSIDE_WHEN > 0) == (side > 0)
    return 2 if (k > 1 / 90 and not inside) else 1


class Mesh:
    def __init__(self): self.v, self.uv, self.idx = [], [], []

    def quad_strip(self, rows):
        """rows: per cross-section, a list of (point, uv) across. Joins each row to the next, round the loop."""
        base = len(self.v); w = len(rows[0])
        for r in rows:
            for p, t in r: self.v.append(p); self.uv.append(t)
        n = len(rows)
        for i in range(n):
            a, b = base + i * w, base + ((i + 1) % n) * w
            for k in range(w - 1):
                self.idx += [a + k, b + k, a + k + 1, a + k + 1, b + k, b + k + 1]

    def quad(self, p, uv):
        base = len(self.v); self.v += p; self.uv += uv
        self.idx += [base, base + 1, base + 2, base, base + 2, base + 3]


def limit(i, side):
    """On the inside of a bend nothing may lie further out than the bend's radius, or the ground would fold over."""
    k = max(abs(CURV[(i + d) % N]) for d in range(-3, 4))
    inside = (CURV[i] * LEFT_IS_INSIDE_WHEN > 0) == (side > 0)
    return max(HALF + KERB + 0.5, 0.85 / k) if inside and k > 1e-6 else 1e9


LIMIT = {s: [limit(i, s) for i in range(N)] for s in (1, -1)}


def at(i, off, y):
    if abs(off) > HALF:
        side = 1 if off > 0 else -1
        off = side * min(abs(off), LIMIT[side][i])
    return (C[i][0] + NRM[i][0] * off, y, C[i][1] + NRM[i][1] * off)


meshes = {k: Mesh() for k in ("asphalt", "curb", "grass", "sand", "walls2", "top2", "paint")}
dist = [i * LENGTH / N for i in range(N)]
# Asphalt: one band, 4 points across so the hills bend it smoothly
meshes["asphalt"].quad_strip([[(at(i, o, H[i]), (dist[i] / 8.0, (o + HALF) / 8.0)) for o in (-HALF, -HALF / 3, HALF / 3, HALF)]
                              for i in range(N)])
# Beside it, per side, piece by piece: what lies there decides the material of each quad
for side in (1, -1):
    for i in range(N):
        j = (i + 1) % N
        ci = corner(i, side)
        o0, o1, o2, o3 = HALF, HALF + KERB, HALF + KERB + RUN, WALL_AT
        def band(m, a, b, uvs=None, lift=0.0):
            p = [at(i, a * side, H[i] + lift), at(j, a * side, H[j] + lift), at(j, b * side, H[j] + lift), at(i, b * side, H[i] + lift)]
            if side < 0: p = [p[1], p[0], p[3], p[2]]
            meshes[m].quad(p, uvs or [(0, 0)] * 4)
        if ci:
            u0, u1 = dist[i] / 4.0, dist[i] / 4.0 + STEP / 4.0     # red and white every 2 m
            band("curb", o0, o1, [(u0, 0), (u1, 0), (u1, 1), (u0, 1)] if side > 0 else [(u1, 0), (u0, 0), (u0, 1), (u1, 1)], 0.03)
        else:
            band("grass", o0, o1)
        band("sand" if ci == 2 else "grass", o1, o2)
        band("grass", o2, o3)
        # the wall: its face to the road, its top and its back
        y0i, y0j = H[i] - 0.3, H[j] - 0.3
        a, b = o3 * side, (o3 + WALL_T) * side
        faces = [[at(i, a, y0i), at(j, a, y0j), at(j, a, H[j] + WALL_H), at(i, a, H[i] + WALL_H)],
                 [at(i, a, H[i] + WALL_H), at(j, a, H[j] + WALL_H), at(j, b, H[j] + WALL_H), at(i, b, H[i] + WALL_H)],
                 [at(i, b, H[i] + WALL_H), at(j, b, H[j] + WALL_H), at(j, b, y0j), at(i, b, y0i)]]
        for f in faces:
            if side < 0: f = [f[1], f[0], f[3], f[2]]
            meshes["walls2"].quad(f, [(dist[i] / 3.0, 1), (dist[j] / 3.0, 1), (dist[j] / 3.0, 0), (dist[i] / 3.0, 0)])   # top of the picture up
        # ground from the wall out, down to the plain
        steps = 6
        for k in range(steps):
            t0, t1 = k / steps, (k + 1) / steps
            r0i, r1i = o3 + (REACH[side][i] - o3) * t0, o3 + (REACH[side][i] - o3) * t1
            r0j, r1j = o3 + (REACH[side][j] - o3) * t0, o3 + (REACH[side][j] - o3) * t1
            yi0, yi1 = H[i] + (PLAIN - H[i]) * smoothstep(t0), H[i] + (PLAIN - H[i]) * smoothstep(t1)
            yj0, yj1 = H[j] + (PLAIN - H[j]) * smoothstep(t0), H[j] + (PLAIN - H[j]) * smoothstep(t1)
            p = [at(i, r0i * side, yi0 - 0.02), at(j, r0j * side, yj0 - 0.02), at(j, r1j * side, yj1 - 0.02), at(i, r1i * side, yi1 - 0.02)]
            if side < 0: p = [p[1], p[0], p[3], p[2]]
            meshes["top2"].quad(p, [(q[0] / 20.0, q[2] / 20.0) for q in p])
# The plain under it all, a little below the lowest ground
xs = [p[0] for p in C]; zs = [p[1] for p in C]
x0, x1, z0, z1 = min(xs) - 600, max(xs) + 600, min(zs) - 600, max(zs) + 600
meshes["top2"].quad([(x0, PLAIN - 0.05, z0), (x0, PLAIN - 0.05, z1), (x1, PLAIN - 0.05, z1), (x1, PLAIN - 0.05, z0)],
                    [(x0 / 20, z0 / 20), (x0 / 20, z1 / 20), (x1 / 20, z1 / 20), (x1 / 20, z0 / 20)])
# The start line, across the asphalt
def line_corner(off, ahead):
    return (C[0][0] + DIR[0][0] * ahead + NRM[0][0] * off, H[0] + 0.02, C[0][1] + DIR[0][1] * ahead + NRM[0][1] * off)
meshes["paint"].quad([line_corner(-HALF, 0.0), line_corner(-HALF, 0.6), line_corner(HALF, 0.6), line_corner(HALF, 0.0)],
                     [(0, 0), (1, 0), (1, 1), (0, 1)])


# ---- pictures, from noise ----
def noise_picture(size, base, spread, blur=1.0, seed=1):
    rnd = random.Random(seed)
    im = Image.effect_noise((size, size), 64).filter(ImageFilter.GaussianBlur(blur))
    px = im.load(); out = Image.new("RGB", (size, size)); po = out.load()
    for y in range(size):
        for x in range(size):
            v = (px[x, y] - 128) / 128.0
            po[x, y] = tuple(max(0, min(255, int(base[k] + spread[k] * v + rnd.uniform(-4, 4)))) for k in range(3))
    return out


def kerb_picture():
    im = Image.new("RGB", (256, 64), (235, 235, 230)); d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 127, 63], fill=(200, 24, 24))
    return im.filter(ImageFilter.GaussianBlur(0.6))


def wall_picture():
    im = noise_picture(256, (168, 166, 160), (22, 22, 22), 1.2, 3); d = ImageDraw.Draw(im)
    for x in (0, 255): d.line([(x, 0), (x, 255)], fill=(120, 118, 112), width=3)
    d.rectangle([0, 0, 255, 22], fill=(200, 26, 26))           # a red band along the top: the colour of the game
    return im


PICTURES = {"asphalt": noise_picture(512, (92, 92, 94), (26, 26, 26), 0.8, 1), "curb": kerb_picture(),
            "grass": noise_picture(256, (78, 112, 52), (30, 34, 20), 1.0, 2), "sand": noise_picture(256, (196, 178, 140), (34, 30, 24), 0.6, 4),
            "walls2": wall_picture(), "top2": noise_picture(256, (84, 106, 58), (26, 30, 18), 1.5, 5),
            "paint": Image.new("RGB", (8, 8), (238, 238, 238))}


# ---- glb ----
def normals(m):
    acc = [[0.0, 0.0, 0.0] for _ in m.v]
    for t in range(0, len(m.idx), 3):
        a, b, c = (m.v[k] for k in m.idx[t:t + 3])
        u = [b[k] - a[k] for k in range(3)]; w = [c[k] - a[k] for k in range(3)]
        n = [u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]]
        for k in m.idx[t:t + 3]:
            for q in range(3): acc[k][q] += n[q]
    out = []
    for n in acc:
        L = math.sqrt(n[0] ** 2 + n[1] ** 2 + n[2] ** 2) or 1.0
        out.append((n[0] / L, n[1] / L, n[2] / L))
    return out


blob = bytearray(); views, accessors, gl_meshes, nodes, materials, textures, images = [], [], [], [], [], [], []


def add_view(data, target=None):
    while len(blob) % 4: blob.append(0)
    views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data), **({"target": target} if target else {})})
    blob.extend(data)
    return len(views) - 1


def add_accessor(values, kind, comp=5126):
    if kind == "SCALAR":
        data = struct.pack("<%dI" % len(values), *values); a = {"componentType": 5125, "count": len(values), "type": "SCALAR"}
        a["bufferView"] = add_view(data, 34963)
    else:
        k = {"VEC2": 2, "VEC3": 3}[kind]; flat = [c for v in values for c in v]
        data = struct.pack("<%df" % len(flat), *flat)
        a = {"componentType": 5126, "count": len(values), "type": kind, "bufferView": add_view(data, 34962)}
        if kind == "VEC3":
            a["min"] = [min(v[q] for v in values) for q in range(3)]; a["max"] = [max(v[q] for v in values) for q in range(3)]
    accessors.append(a)
    return len(accessors) - 1


for name, m in meshes.items():
    if not m.idx: continue
    buf = io.BytesIO(); PICTURES[name].save(buf, "PNG")
    images.append({"name": name, "mimeType": "image/png", "bufferView": add_view(buf.getvalue())})
    textures.append({"source": len(images) - 1, "sampler": 0})
    materials.append({"name": name, "pbrMetallicRoughness": {"baseColorTexture": {"index": len(textures) - 1},
                      "metallicFactor": 0.0, "roughnessFactor": 0.9}})
    prim = {"attributes": {"POSITION": add_accessor(m.v, "VEC3"), "NORMAL": add_accessor(normals(m), "VEC3"),
                           "TEXCOORD_0": add_accessor(m.uv, "VEC2")}, "indices": add_accessor(m.idx, "SCALAR"),
            "material": len(materials) - 1}
    gl_meshes.append({"name": name, "primitives": [prim]})
    nodes.append({"name": name, "mesh": len(gl_meshes) - 1})
while len(blob) % 4: blob.append(0)
doc = {"asset": {"version": "2.0", "generator": "tools/make_redline_park.py"}, "scene": 0,
       "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": gl_meshes, "materials": materials,
       "textures": textures, "images": images, "samplers": [{"wrapS": 10497, "wrapT": 10497}],
       "accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
js = json.dumps(doc, separators=(",", ":")).encode(); js += b" " * (-len(js) % 4)
os.makedirs(os.path.dirname(OUT), exist_ok=True)
with open(OUT, "wb") as f:
    f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(blob)))
    f.write(struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))
print("model", OUT, round(os.path.getsize(OUT) / 1e6, 1), "MB,", N, "cross-sections,", round(LENGTH), "m")

# ---- racing line: between the edges, the line that bends the least (as in tools/make_line.py) ----
lo_hi = HALF - EDGE - MARGIN
def pick(v, n): return [v[int(i * len(v) / n) % len(v)] for i in range(n)]
M = round(LENGTH / 5)
e = None
for n, it in ((M // 8, 6000), (M // 4, 4000), (M // 2, 3000), (M, 3000)):
    x, z = pick([p[0] for p in C], n), pick([p[1] for p in C], n)
    nr = []
    for i in range(n):
        dx, dz = x[(i + 1) % n] - x[i - 1], z[(i + 1) % n] - z[i - 1]; L = math.hypot(dx, dz); nr.append((-dz / L, dx / L))
    e = [0.0] * n if e is None else [e[int(i * len(e) / n) % len(e)] for i in range(n)]
    px_, pz_ = [x[i] + nr[i][0] * e[i] for i in range(n)], [z[i] + nr[i][1] * e[i] for i in range(n)]
    for s in range(it):
        for i in range(n):
            a, b, c, dd = i - 2, i - 1, (i + 1) % n, (i + 2) % n
            gx = px_[a] - 4 * px_[b] + 6 * px_[i] - 4 * px_[c] + px_[dd]; gz = pz_[a] - 4 * pz_[b] + 6 * pz_[i] - 4 * pz_[c] + pz_[dd]
            v = max(-lo_hi, min(lo_hi, e[i] - 1.5 * (gx * nr[i][0] + gz * nr[i][1]) / 6))
            e[i] = v; px_[i] = x[i] + nr[i][0] * v; pz_[i] = z[i] + nr[i][1] * v
y = pick(H, M)
fmt = lambda v: ",".join("%.2f" % a for a in v)
room = [v for i in range(M) for v in (max(e[i] + HALF - EDGE, 0.0), max(HALF - e[i] - EDGE, 0.0))]
open(LINE, "w", encoding="utf-8", newline="\n").write('''extends RefCounted
## Racing line of Redline Park, one point every ~5 m, in the model's own world coordinates.
## Point 0 is on the start line; the list runs in racing direction.
## Made by tools/make_redline_park.py with the circuit itself; never change the numbers by hand.

const XYZ: Array = [%s]

## Metres from the racing line to the edge of the asphalt on its left and right, less the painted edge line.
const ROOM: Array = [%s]


static func line() -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in range(0, XYZ.size(), 3):
		pts.append(Vector3(XYZ[i], XYZ[i + 1], XYZ[i + 2]))
	return pts


## x = to the left, y = to the right.
static func room() -> PackedVector2Array:
	var r := PackedVector2Array()
	for i in range(0, ROOM.size(), 2):
		r.append(Vector2(ROOM[i], ROOM[i + 1]))
	return r
''' % (fmt(v for i in range(M) for v in (px_[i], y[i], pz_[i])), fmt(room)))
print("line", LINE, M, "points")
