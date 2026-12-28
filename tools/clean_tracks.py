"""Removes stray boxes the downloaded circuit models leave standing on, beside or just above the road.

They are small closed cubes (12 triangles), left over from building the models; a car that hits one stops dead.
Their triangles are made empty (all three corners on one point), so each file keeps its size and layout and nothing
else changes. A gantry too low for a bus is stretched upwards instead (LIFTS), so it is still there to see.
Running it again does no harm. Import the circuits again in Godot afterwards:
    python tools/clean_tracks.py
"""
import json, os, struct

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# file: [(material, (x from, to), (y from, to), (z from, to)), ...] in the model's own metres
BOXES = {
    "models/tracks/monza/monza.glb": [
        ("apsh-shader-norm.005", (41.0, 42.6), (194.0, 196.0), (658.6, 660.3)),       # on the way to the Parabolica
        ("apsh-shader-norm.005", (-215.5, -213.3), (195.7, 197.2), (409.0, 411.8)),   # by the main straight
        # Three small boards hanging 2.5 m above the edge of the back straight: a bus or a lorry hits them
        ("serraglio.003", (38.7, 39.5), (196.7, 197.7), (669.3, 670.7)),
        ("serraglio.003", (63.6, 64.4), (198.2, 199.2), (432.9, 434.3)),
        ("serraglio.003", (93.3, 94.1), (199.7, 200.8), (142.5, 143.8)),
    ],
    "models/tracks/nurburgring/nurburgring.glb": [
        ("Object5721Mtl.002", (-142.6, -140.3), (60.6, 62.9), (-737.3, -735.4)),      # after the NGK chicane
    ],
}
# file: [(material, (x from, to), (z from, to), from height, times taller, done once it reaches this height), ...]
# Every corner inside the box above `from height` moves up, so that height times taller.
LIFTS = {
    "models/tracks/nurburgring/nurburgring.glb": [
        # the gantry after the first corners: its beam is 3.2 m above the road; 4.2 m now
        ("Object5721Mtl.002", (-21.8, -13.0), (-17.2, -9.8), 54.6, 1.5, 59.0),
    ],
}


def clean(path, boxes, lifts=()):
    data = bytearray(open(path, "rb").read())
    n = struct.unpack_from("<I", data, 12)[0]
    j = json.loads(data[20:20 + n])
    base = 20 + n + 8                                      # where the binary chunk's bytes start

    def view(i):
        a = j["accessors"][i]
        bv = j["bufferViews"][a["bufferView"]]
        return a, base + bv.get("byteOffset", 0) + a.get("byteOffset", 0), bv.get("byteStride")

    def mul(A, B):
        return [[sum(A[r][k] * B[k][c] for k in range(4)) for c in range(4)] for r in range(4)]

    def matrix(node):
        if "matrix" in node:
            m = node["matrix"]
            return [[m[c * 4 + r] for c in range(4)] for r in range(4)]
        t = node.get("translation", [0, 0, 0])
        x, y, z, w = node.get("rotation", [0, 0, 0, 1])
        s = node.get("scale", [1, 1, 1])
        R = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
             [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
             [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
        return [[R[r][c] * s[c] for c in range(3)] + [t[r]] for r in range(3)] + [[0, 0, 0, 1]]

    emptied = 0
    lifted = 0

    def inverse3(M):
        a = [row[:3] for row in M[:3]]
        det = (a[0][0] * (a[1][1] * a[2][2] - a[1][2] * a[2][1]) - a[0][1] * (a[1][0] * a[2][2] - a[1][2] * a[2][0])
               + a[0][2] * (a[1][0] * a[2][1] - a[1][1] * a[2][0]))
        return [[(a[(c + 1) % 3][(r + 1) % 3] * a[(c + 2) % 3][(r + 2) % 3]
                  - a[(c + 1) % 3][(r + 2) % 3] * a[(c + 2) % 3][(r + 1) % 3]) / det for c in range(3)] for r in range(3)]

    def lift(p, M, mine):
        nonlocal lifted
        pa, po, ps = view(p["attributes"]["POSITION"])
        ps = ps or 12
        inv = inverse3(M)
        for (x0, x1), (z0, z1), base, times, done in mine:
            inside = []
            for k in range(pa["count"]):
                v = struct.unpack_from("<3f", data, po + k * ps)
                w = [M[r][0] * v[0] + M[r][1] * v[1] + M[r][2] * v[2] + M[r][3] for r in range(3)]
                if x0 <= w[0] <= x1 and z0 <= w[2] <= z1 and w[1] > base:
                    inside.append((k, v, w[1]))
            if any(y >= done for _, _, y in inside):
                continue                                   # lifted already
            for k, v, y in inside:
                up = (y - base) * (times - 1.0)            # world metres up, turned into the mesh's own axes
                struct.pack_into("<3f", data, po + k * ps, *[v[r] + inv[r][1] * up for r in range(3)])
                lifted += 1

    def walk(i, M):
        nonlocal emptied
        node = j["nodes"][i]
        M = mul(M, matrix(node))
        for p in j["meshes"][node["mesh"]]["primitives"] if "mesh" in node else []:
            name = j["materials"][p["material"]]["name"]
            ups = [b[1:] for b in lifts if b[0] == name]
            if ups:
                lift(p, M, ups)
            mine = [b[1:] for b in boxes if b[0] == name]
            if not mine:
                continue
            pa, po, ps = view(p["attributes"]["POSITION"])
            ps = ps or 12
            ia, io, _ = view(p["indices"])
            fmt, size = {5125: ("<I", 4), 5123: ("<H", 2), 5121: ("<B", 1)}[ia["componentType"]]

            def corner(k):
                v = struct.unpack_from("<3f", data, po + k * ps)
                return [M[r][0] * v[0] + M[r][1] * v[1] + M[r][2] * v[2] + M[r][3] for r in range(3)]
            for t in range(0, ia["count"], 3):
                ks = [struct.unpack_from(fmt, data, io + (t + q) * size)[0] for q in range(3)]
                pts = [corner(k) for k in ks]
                if any(all(box[a][0] <= p_[a] <= box[a][1] for p_ in pts for a in range(3)) for box in mine):
                    for q in range(3):
                        struct.pack_into(fmt, data, io + (t + q) * size, ks[0])
                    emptied += 1
        for c in node.get("children", []):
            walk(c, M)

    for r in j["scenes"][0]["nodes"]:
        walk(r, [[float(a == b) for b in range(4)] for a in range(4)])
    open(path, "wb").write(data)
    print("%s: emptied %d triangles, lifted %d corners" % (os.path.basename(path), emptied, lifted))


if __name__ == "__main__":
    for name, boxes in BOXES.items():
        clean(os.path.join(ROOT, name), boxes, LIFTS.get(name, ()))
