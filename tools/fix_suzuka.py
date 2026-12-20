#!/usr/bin/env python3
"""Makes suzuka.glb from the download: python3 tools/fix_suzuka.py <suzuka_circuit_2001_layout.glb>

In the model as it comes, parts of the road on the pit straight and two other straights lost their texture: they
belong to the see-through tree material with every texture coordinate at 0, so the sky shows through a hole in the
asphalt. This finds them (flat pieces without texture coordinates that touch the road at the same height, and what
joins them) and adds them again as a mesh of their own, "road_patch", in plain asphalt. It also paints over the
sponsor boards (tools/suzuka_boards.py). Nothing else changes."""
import json, struct, math, sys

TREES = "Merged_materials"
ROAD = ("282_69", "282_64")          # the asphalt, and its part with the grid boxes
PLAIN = "282_63"                     # plain asphalt: its picture is used for the patches
TILE = 6.0                           # metres per repeat of that picture

src = open(sys.argv[1], "rb").read()
jl, = struct.unpack_from("<I", src, 12); j = json.loads(src[20:20 + jl])
bl, = struct.unpack_from("<I", src, 20 + jl); B = bytearray(src[28 + jl:28 + jl + bl])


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
names = [m["name"] for m in j["materials"]]
road, loose = [], []
def walk(i, M):
    nd = j["nodes"][i]; M = mul(M, mat(nd))
    if "mesh" in nd:
        for p in j["meshes"][nd["mesh"]]["primitives"]:
            name = names[p["material"]]
            if name not in ROAD and name != TREES: continue
            P = [tuple(M[r][0] * v[0] + M[r][1] * v[1] + M[r][2] * v[2] + M[r][3] for r in range(3)) for v in acc(p["attributes"]["POSITION"])]
            U = acc(p["attributes"]["TEXCOORD_0"]); ix = [x[0] for x in acc(p["indices"])]
            for k in range(0, len(ix), 3):
                t = [P[ix[k + q]] for q in range(3)]
                if name in ROAD: road.append(t)
                elif all(U[ix[k + q]] == (0.0, 0.0) for q in range(3)): loose.append(t)
    for c in nd.get("children", []): walk(c, M)
for r in j["scenes"][0]["nodes"]: walk(r, [[float(r == c) for c in range(4)] for r in range(4)])

def up(t):
    a, b, c = t; u = [b[i] - a[i] for i in range(3)]; v = [c[i] - a[i] for i in range(3)]
    n = (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]); l = math.sqrt(sum(x * x for x in n)) or 1
    return n[1] / l
loose = [t for t in loose if abs(up(t)) > 0.97]
# Heights of the road in 3 m squares, along the edges of its triangles too
cells = {}
for t in road:
    for a, b in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0])):
        n = int(math.dist((a[0], a[2]), (b[0], b[2])) // 2) + 1
        for k in range(n + 1):
            p = [a[i] + (b[i] - a[i]) * k / n for i in range(3)]; cells.setdefault((int(p[0] // 3), int(p[2] // 3)), []).append(p[1])
def touches(t):
    c = [sum(v[i] for v in t) / 3 for i in range(3)]
    return any(abs(y - c[1]) < 1.2 for gx in range(int(c[0] // 3) - 2, int(c[0] // 3) + 3)
               for gz in range(int(c[2] // 3) - 2, int(c[2] // 3) + 3) for y in cells.get((gx, gz), []))
key = lambda v: (round(v[0], 1), round(v[1], 1), round(v[2], 1))
by_corner = {}
for i, t in enumerate(loose):
    for v in t: by_corner.setdefault(key(v), []).append(i)
keep = {i for i, t in enumerate(loose) if touches(t)}
todo = list(keep)
while todo:                        # and whatever is joined to them
    for v in loose[todo.pop()]:
        for k in by_corner[key(v)]:
            if k not in keep: keep.add(k); todo.append(k)
patch = [loose[i] if up(loose[i]) > 0 else [loose[i][0], loose[i][2], loose[i][1]] for i in sorted(keep)]
print("patch triangles", len(patch), "of", len(loose), "loose ones")

# The new mesh, appended to the binary part
pos = [v for t in patch for v in t]
data = b"".join(struct.pack("<3f", *v) for v in pos)
nrm = b"".join(struct.pack("<3f", 0.0, 1.0, 0.0) for v in pos)
uvs = b"".join(struct.pack("<2f", v[0] / TILE, v[2] / TILE) for v in pos)
idx = b"".join(struct.pack("<I", i) for i in range(len(pos)))
def add(blob, kind, comp, count, target, extra=None):
    while len(B) % 4: B.append(0)
    j["bufferViews"].append({"buffer": 0, "byteOffset": len(B), "byteLength": len(blob), "target": target})
    B.extend(blob)
    a = {"bufferView": len(j["bufferViews"]) - 1, "componentType": comp, "count": count, "type": kind}
    a.update(extra or {}); j["accessors"].append(a)
    return len(j["accessors"]) - 1
lo = [min(v[i] for v in pos) for i in range(3)]; hi = [max(v[i] for v in pos) for i in range(3)]
a_pos = add(data, "VEC3", 5126, len(pos), 34962, {"min": lo, "max": hi})
a_nrm = add(nrm, "VEC3", 5126, len(pos), 34962)
a_uv = add(uvs, "VEC2", 5126, len(pos), 34962)
a_idx = add(idx, "SCALAR", 5125, len(pos), 34963)
plain = j["materials"][names.index(PLAIN)]
j["materials"].append({"name": "road_patch", "pbrMetallicRoughness": {"baseColorTexture": plain["pbrMetallicRoughness"]["baseColorTexture"], "metallicFactor": 0.0, "roughnessFactor": 0.9}})
j["meshes"].append({"name": "road_patch", "primitives": [{"attributes": {"POSITION": a_pos, "NORMAL": a_nrm, "TEXCOORD_0": a_uv}, "indices": a_idx, "material": len(j["materials"]) - 1}]})
j["nodes"].append({"name": "road_patch", "mesh": len(j["meshes"]) - 1})
j["scenes"][0]["nodes"].append(len(j["nodes"]) - 1)

# The sponsor boards painted over (tools/suzuka_boards.py). The binary part is laid out again, so the old pictures
# are gone from the file and not only unused.
sys.path.insert(0, "tools")
import suzuka_boards
swap = {j["images"][n]["bufferView"]: n for n in suzuka_boards.BOARDS}
fresh = bytearray()
for k, v in enumerate(j["bufferViews"]):
    o = v.get("byteOffset", 0); blob = bytes(B[o:o + v["byteLength"]])
    if k in swap: blob = suzuka_boards.paint(swap[k], blob)
    while len(fresh) % 4: fresh.append(0)
    v["byteOffset"] = len(fresh); v["byteLength"] = len(blob); fresh.extend(blob)
B = fresh
j["buffers"][0]["byteLength"] = len(B)
js = json.dumps(j, separators=(",", ":")).encode()
js += b" " * (-len(js) % 4)
while len(B) % 4: B.append(0)
out = struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(B)) + struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(B), 0x004E4942) + bytes(B)
open("models/tracks/suzuka/suzuka.glb", "wb").write(out)
print("wrote models/tracks/suzuka/suzuka.glb", len(out) // 1000000, "MB")
