#!/usr/bin/env python3
"""Makes tracks/suzuka_line.gd from models/tracks/suzuka/suzuka.glb. Run from the project folder: python3 tools/make_line_suzuka.py

The Suzuka model has no white lines to follow (Silverstone's tools/make_line.py uses them), so this draws the
road material from above into a picture, walks along it and measures the road's edges to both sides at every
step. Where the circuit crosses itself on the bridge the measure is too wide, and the walk keeps going straight.
A list of points round the circuit (WAY) picks the right branch where the east course joins.
Heights come from the road triangles under each point, taking the level nearest the previous one."""
import json, struct, math, sys, os
from PIL import Image, ImageDraw

ROAD = ("282_69", "282_64", "road_patch")     # the asphalt, its part with the grid boxes, and the pieces tools/fix_suzuka.py put back
START = (503.0, 640.0)      # a point on the pit straight, and the way the race runs there
HEADING = (0.0, 1.0)
PX = 0.5                    # metres per pixel of the drawn road
STEP = 2.0                  # metres per step of the walk
MARGIN = 1.6                # half a car and some air, from the racing line to the edge of the asphalt
EDGE = 0.4                  # the painted edge line is part of the asphalt but the kerbs start right after it
ROOM_MAX = 7.6              # room written out is at most this to either side: by the grid the pit exit joins on the
                            # same asphalt, parted from the track only by paint the walk cannot see


def load(path):
    f = open(path, "rb"); f.read(12); n, _ = struct.unpack("<II", f.read(8)); j = json.loads(f.read(n)); f.read(8); B = f.read()
    def acc(i):
        a = j["accessors"][i]; bv = j["bufferViews"][a["bufferView"]]; o = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        fm = "<" + str({"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]) + {5126: "f", 5125: "I", 5123: "H"}[a["componentType"]]
        k = struct.calcsize(fm); st = bv.get("byteStride", k)
        return [struct.unpack_from(fm, B, o + x * st) for x in range(a["count"])]
    def mul(A, C): return [[sum(A[r][k] * C[k][c] for k in range(4)) for c in range(4)] for r in range(4)]
    def mat(nd):
        if "matrix" in nd: m = nd["matrix"]; return [[m[c * 4 + r] for c in range(4)] for r in range(4)]
        t = nd.get("translation", [0, 0, 0]); x, y, z, w = nd.get("rotation", [0, 0, 0, 1]); s = nd.get("scale", [1, 1, 1])
        R = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
        return [[R[r][c] * s[c] for c in range(3)] + [t[r]] for r in range(3)] + [[0, 0, 0, 1]]
    tris = []
    def walk(i, M):
        nd = j["nodes"][i]; M = mul(M, mat(nd))
        if "mesh" in nd:
            for p in j["meshes"][nd["mesh"]]["primitives"]:
                if j["materials"][p["material"]]["name"] not in ROAD: continue
                P = [tuple(M[r][0] * v[0] + M[r][1] * v[1] + M[r][2] * v[2] + M[r][3] for r in range(3)) for v in acc(p["attributes"]["POSITION"])]
                ix = [x[0] for x in acc(p["indices"])]
                tris.extend((P[ix[k]], P[ix[k + 1]], P[ix[k + 2]]) for k in range(0, len(ix), 3))
        for c in nd.get("children", []): walk(c, M)
    for r in j["scenes"][0]["nodes"]: walk(r, [[float(r == c) for c in range(4)] for r in range(4)])
    return tris


tris = load("models/tracks/suzuka/suzuka.glb")
xs = [v[0] for t in tris for v in t]; zs = [v[2] for t in tris for v in t]
X0, Z0 = min(xs) - 10, min(zs) - 10
W, H = int((max(xs) - X0 + 10) / PX), int((max(zs) - Z0 + 10) / PX)
pic = Image.new("1", (W, H), 0); d = ImageDraw.Draw(pic)
for t in tris:
    d.polygon([((v[0] - X0) / PX, (v[2] - Z0) / PX) for v in t], fill=1)
px = pic.load()
def road(x, z):
    i, k = int((x - X0) / PX), int((z - Z0) / PX)
    return 0 <= i < W and 0 <= k < H and px[i, k]
# Triangles by 10 m squares, for the heights
grid = {}
for t in tris:
    for gi in range(int(min(v[0] for v in t) // 10), int(max(v[0] for v in t) // 10) + 1):
        for gk in range(int(min(v[2] for v in t) // 10), int(max(v[2] for v in t) // 10) + 1): grid.setdefault((gi, gk), []).append(t)
def heights(x, z):
    out = []
    for a, b, c in grid.get((int(x // 10), int(z // 10)), []):
        x1, z1, x2, z2 = b[0] - a[0], b[2] - a[2], c[0] - a[0], c[2] - a[2]; det = x1 * z2 - x2 * z1
        if abs(det) < 1e-6: continue
        s = ((x - a[0]) * z2 - x2 * (z - a[2])) / det; t = (x1 * (z - a[2]) - (x - a[0]) * z1) / det
        if s >= -0.01 and t >= -0.01 and s + t <= 1.01: out.append(a[1] + s * (b[1] - a[1]) + t * (c[1] - a[1]))
    return out

def side(x, z, nx, nz):
    k = 0.0
    while k < 30.0 and road(x + nx * (k + 0.25), z + nz * (k + 0.25)): k += 0.25
    return k

# The way round, so the walk takes the right branch where roads meet (the east course joins in two places).
# Points of a picture of the road at 1.5 m per pixel (x, z from the corner of the road), from the start on.
WAY = [(683, 1250), (660, 1320), (600, 1335), (575, 1290), (578, 1180), (545, 1140), (530, 1100), (548, 1060),
       (555, 1010), (520, 960), (500, 910), (520, 870), (585, 830), (590, 780), (575, 735), (540, 700), (480, 675),
       (430, 672), (370, 685), (318, 695), (232, 632), (255, 580), (300, 500), (330, 448), (365, 420), (398, 388),
       (402, 400), (380, 410), (300, 412), (220, 405), (160, 360), (128, 318), (100, 235), (97, 160), (118, 90), (100, 25), (55, 12),
       (18, 40), (20, 110), (60, 250), (150, 380), (255, 580), (315, 635), (430, 636), (520, 630), (582, 642),
       (598, 668), (640, 688), (675, 720), (685, 800), (685, 1000)]
WAY = [(X0 + px_ * 1.5, Z0 + pz * 1.5) for px_, pz in WAY]
x, z = START; hx, hz = HEADING; C = []; widths = []; y = None; nxt = 0
for step in range(8000):
    nx, nz = -hz, hx                         # to the right of the way it goes
    if not road(x, z):                       # drifted off: back to the nearest road beside it
        for k in [q * 0.5 for q in range(1, 80)]:
            if road(x + nx * k, z + nz * k): x += nx * (k + 2.0); z += nz * (k + 2.0); break
            if road(x - nx * k, z - nz * k): x -= nx * (k + 2.0); z -= nz * (k + 2.0); break
    l, r = side(x, z, -nx, -nz), side(x, z, nx, nz)
    usual = sorted(widths[-60:])[len(widths[-60:]) // 2] if widths else l + r
    if 4.0 < l + r < usual * 1.35 and l + r < 26:     # an ordinary piece of road: move towards its middle
        x += nx * (r - l) * 0.25; z += nz * (r - l) * 0.25
        widths.append(l + r)
        w = l + r
    else:
        w = usual                             # the bridge, a junction or a wide run-off: no edges to go by
    hs = heights(x, z)
    if hs: y = min(hs, key=lambda h: abs(h - y)) if y is not None else max(hs)
    C.append((x, y, z, w))
    if nxt < len(WAY):
        wx, wz = WAY[nxt]; dx, dz = wx - x, wz - z; dist = math.hypot(dx, dz)
        if dist < 12.0 or (dist < 40.0 and dx * hx + dz * hz < 0): nxt += 1
        else:
            # steer towards the next point of the way, and along the road
            k = 0.15
            if len(C) > 4:
                ax, az = x - C[-5][0], z - C[-5][2]; L = math.hypot(ax, az) or 1
                hx, hz = hx * 0.4 + ax / L * 0.35 + dx / dist * k, hz * 0.4 + az / L * 0.35 + dz / dist * k
            else:
                hx, hz = hx + dx / dist * k, hz + dz / dist * k
            L = math.hypot(hx, hz); hx /= L; hz /= L
    x += hx * STEP; z += hz * STEP
    if nxt >= len(WAY) and math.hypot(x - C[0][0], z - C[0][2]) < STEP * 2: print("closed after", step, "steps"); break
else:
    print("did not close at way point", nxt); sys.exit(1)
print("points", len(C), "width 5/50/95%", [round(sorted(c[3] for c in C)[int(q * len(C))], 1) for q in (.05, .5, .95)])

# Between the edges, the line that bends the least (as in tools/make_line.py)
def smooth(v, r): n = len(v); return [sum(v[(i + k) % n] for k in range(-r, r + 1)) / (2 * r + 1) for i in range(n)]
Xs, Ys, Zs = (smooth([c[k] for c in C], 3) for k in range(3)); Ws = smooth([c[3] for c in C], 6)
# Evenly spaced by distance: where the walk wavered its steps bunch up, and bunched points make false bends
def even(Xs, Ys, Zs, Ws, gap):
    acc = [0.0]
    for i in range(1, len(Xs) + 1):
        acc.append(acc[-1] + math.dist((Xs[i - 1], Zs[i - 1]), (Xs[i % len(Xs)], Zs[i % len(Xs)])))
    out = ([], [], [], []); j = 0; n = int(acc[-1] / gap)
    for k in range(n):
        t = k * acc[-1] / n
        while acc[j + 1] < t: j += 1
        f = (t - acc[j]) / max(acc[j + 1] - acc[j], 1e-9); q = (j + 1) % len(Xs)
        for o, v in zip(out, (Xs, Ys, Zs, Ws)): o.append(v[j] + (v[q] - v[j]) * f)
    return out
Xs, Ys, Zs, Ws = even(Xs, Ys, Zs, Ws, 1.0)
Xs, Zs = smooth(Xs, 4), smooth(Zs, 4)
length = sum(math.dist((Xs[i - 1], Zs[i - 1]), (Xs[i], Zs[i])) for i in range(len(Xs)))
N = round(length / 5)
def pick(v, n): return [v[int(i * len(v) / n) % len(v)] for i in range(n)]
def normals(x, z):
    n = len(x); r = []
    for i in range(n):
        dx, dz = x[(i + 1) % n] - x[i - 1], z[(i + 1) % n] - z[i - 1]; l = math.hypot(dx, dz); r.append((-dz / l, dx / l))
    return r
def edges(x, z, nr, w):
    """Where the asphalt really is along each normal, as [left, right] in metres from the smoothed middle (left
    negative). The smoothing pulls the middle across the inside of tight bends, so the road is not w/2 to either
    side there. The interval nearest the middle is taken, and never wider than the measured width: at the bridge
    the road below shows in the picture too."""
    out = []
    for i in range(len(x)):
        on = [t * 0.25 for t in range(-120, 121) if road(x[i] + nr[i][0] * t * 0.25, z[i] + nr[i][1] * t * 0.25)]
        if not on:
            out.append((-w[i] / 2, w[i] / 2)); continue
        runs, a = [], on[0]
        for b, c in zip(on, on[1:] + [None]):
            if c is None or c - b > 0.3: runs.append((a, b)); a = c
        a, b = min(runs, key=lambda r: 0 if r[0] <= 0 <= r[1] else min(abs(r[0]), abs(r[1])))
        out.append((max(a, -w[i] / 2 - 1.0), min(b, w[i] / 2 + 1.0)))
    return out

e = None
for n, it in ((N // 8, 6000), (N // 4, 4000), (N // 2, 3000), (N, 3000)):
    x, z, w = pick(Xs, n), pick(Zs, n), pick(Ws, n); nr = normals(x, z)
    ed = edges(x, z, nr, w)
    lo = [ed[i][0] + EDGE + MARGIN for i in range(n)]; hi = [ed[i][1] - EDGE - MARGIN for i in range(n)]
    for i in range(n):
        if lo[i] > hi[i]: lo[i] = hi[i] = (ed[i][0] + ed[i][1]) / 2
    e = [0.] * n if e is None else [e[int(i * len(e) / n) % len(e)] for i in range(n)]
    px_, pz_ = [x[i] + nr[i][0] * e[i] for i in range(n)], [z[i] + nr[i][1] * e[i] for i in range(n)]
    for s in range(it):
        for i in range(n):
            a, b, c, dd = i - 2, i - 1, (i + 1) % n, (i + 2) % n
            gx = px_[a] - 4 * px_[b] + 6 * px_[i] - 4 * px_[c] + px_[dd]; gz = pz_[a] - 4 * pz_[b] + 6 * pz_[i] - 4 * pz_[c] + pz_[dd]
            v = max(lo[i], min(hi[i], e[i] - 1.5 * (gx * nr[i][0] + gz * nr[i][1]) / 6))
            e[i] = v; px_[i] = x[i] + nr[i][0] * v; pz_[i] = z[i] + nr[i][1] * v
y = pick(Ys, N)
cur = []
for i in range(N):
    ax, az, bx, bz, cx, cz = px_[i - 2], pz_[i - 2], px_[i], pz_[i], px_[(i + 2) % N], pz_[(i + 2) % N]
    A = abs((bx - ax) * (cz - az) - (cx - ax) * (bz - az)); cur.append(2 * A / (math.dist((ax, az), (bx, bz)) * math.dist((bx, bz), (cx, cz)) * math.dist((ax, az), (cx, cz)) + 1e-9))
print("points", N, "length", round(sum(math.dist((px_[i - 1], pz_[i - 1]), (px_[i], pz_[i])) for i in range(N))), "tightest radius", round(1 / max(cur), 1))
# Heights again at the final line, so it sits on the road and not on the bridge above or below
yy = []
for i in range(N):
    hs = heights(px_[i], pz_[i]); prev = yy[-1] if yy else y[i]
    yy.append(min(hs, key=lambda h: abs(h - y[i])) if hs else y[i])
fmt = lambda v: ",".join("%.2f" % a for a in v)
open("tracks/suzuka_line.gd", "w", newline="\n").write('''extends RefCounted
## Racing line of the Suzuka model, one point every ~5 m, in the model's own world coordinates.
## Point 0 is on the pit straight; the list runs in racing direction.
## Made by tools/make_line_suzuka.py from the edges of the asphalt; never change the numbers by hand.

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
''' % (fmt(v for i in range(N) for v in (px_[i], yy[i], pz_[i])), fmt(v for i in range(N) for v in (min(max(e[i] - ed[i][0] - EDGE, 0.0), ROOM_MAX), min(max(ed[i][1] - e[i] - EDGE, 0.0), ROOM_MAX)))))
open(sys.argv[1] if len(sys.argv) > 1 else os.devnull, "w").write(json.dumps({"walk": C, "line": [(px_[i], yy[i], pz_[i]) for i in range(N)]}))
