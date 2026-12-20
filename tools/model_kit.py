"""Takes downloaded .glb models apart and puts them together again for the game: real size, nose to -z, the wheels
around the middle, one mesh for each material. Used by tools/build_cars.py. Needs numpy and Pillow."""
import io, json, struct
import numpy as np
from PIL import Image
from prepare_cars import indices, mul, local, read, write


class Part:
    """Triangles that share a material. `p`, `n` and `uv` hold three corners for every triangle."""
    def __init__(self, material, node, p, n, uv, hinge=None):
        self.material, self.node, self.p, self.n, self.uv = material, node, p, n, uv
        self.hinge = hinge            # (name, place) of a part that moves in the game: it hangs under a node of its own

    def __len__(self):
        return len(self.p)

    def take(self, mask, material=None):
        return Part(material or self.material, self.node, self.p[mask], self.n[mask], self.uv[mask], self.hinge)

    @property
    def mid(self):
        return self.p.mean(1)


def _accessor(j, blob, number, width):
    a = j["accessors"][number]
    v = j["bufferViews"][a["bufferView"]]
    at, step = v.get("byteOffset", 0) + a.get("byteOffset", 0), v.get("byteStride", 4 * width)
    raw = np.frombuffer(blob, np.uint8)
    rows = at + step * np.arange(a["count"])[:, None] + np.arange(4 * width)
    return raw[rows].copy().view("<f4").reshape(-1, width).astype(float)


class Model:
    def __init__(self, path):
        self.j, self.blob = read(path)
        self.materials = {m["name"]: m for m in self.j["materials"]}
        self.parts, self.added = [], {}
        todo = [(i, [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]) for i in self.j["scenes"][self.j.get("scene", 0)]["nodes"]]
        while todo:
            i, up = todo.pop(0)
            node = self.j["nodes"][i]
            m = mul(up, local(node))
            todo += [(c, m) for c in node.get("children", [])]
            for q in self.j["meshes"][node["mesh"]]["primitives"] if "mesh" in node else []:
                at = q["attributes"]
                idx = np.array(indices(self.j, self.blob, q)).reshape(-1, 3)
                t = np.array(m).reshape(4, 4).T
                p = _accessor(self.j, self.blob, at["POSITION"], 3) @ t[:3, :3].T + t[:3, 3]
                n = _accessor(self.j, self.blob, at["NORMAL"], 3) @ np.linalg.inv(t[:3, :3])
                n /= np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]
                uv = _accessor(self.j, self.blob, at["TEXCOORD_0"], 2) if "TEXCOORD_0" in at else np.zeros((len(p), 2))
                if np.linalg.det(t[:3, :3]) < 0:         # mirrored
                    idx = idx[:, ::-1]
                self.parts.append(Part(self.j["materials"][q["material"]]["name"], node.get("name", ""), p[idx], n[idx], uv[idx]))

    def stand(self, nose, scale, middle, ground=0.0):
        """Turns the nose to -z. `nose`: "+x" or "+z" in the model; `middle` between the axles and `ground`, as the model has them."""
        turn = np.array([[0, 0, 1], [0, 1, 0], [-1, 0, 0]] if nose == "+x" else [[-1, 0, 0], [0, 1, 0], [0, 0, -1]], float)
        for q in self.parts:
            q.p = (q.p @ turn.T - turn @ np.array([middle[0], ground, middle[1]])) * scale
            q.n = q.n @ turn.T

    def move(self, material, new, where=None):
        """Gives the triangles of a material for which where(part) holds another material."""
        out = []
        for q in self.parts:
            if q.material != material:
                out.append(q)
                continue
            mask = np.ones(len(q), bool) if where is None else where(q)
            out += [x for x in (q.take(mask, new), q.take(~mask)) if len(x)]
        self.parts = out
        if new not in self.materials:
            self.materials[new] = {**json.loads(json.dumps(self.materials[material])), "name": new}

    def drop(self, *materials):
        self.parts = [q for q in self.parts if q.material not in materials]

    def finish(self, name, colour=None, metallic=0.0, roughness=0.5, picture=None, blend=False, mask=False):
        """A material of our own in place of the model's. Colours are as on a screen; the file wants them linear."""
        pbr = {"metallicFactor": metallic, "roughnessFactor": roughness}
        if colour:
            pbr["baseColorFactor"] = [c ** 2.2 for c in colour[:3]] + [colour[3] if len(colour) > 3 else 1.0]
        if picture is not None:
            self.added[name] = picture
            pbr["baseColorTexture"] = {"index": name}
        self.materials[name] = {"name": name, "doubleSided": True, "pbrMetallicRoughness": pbr}
        if blend:
            self.materials[name]["alphaMode"] = "BLEND"
        if mask:
            self.materials[name].update(alphaMode="MASK", alphaCutoff=0.5)

    def picture(self, texture):
        v = self.j["bufferViews"][self.j["images"][self.j["textures"][texture]["source"]]["bufferView"]]
        at = v.get("byteOffset", 0)
        return Image.open(io.BytesIO(self.blob[at:at + v["byteLength"]]))

    def colours(self, part, texture):
        """What colour the picture has in the middle of every triangle, 0 to 1."""
        img = np.asarray(self.picture(texture).convert("RGBA")) / 255.0
        uv = part.uv.mean(1) % 1.0
        return img[(uv[:, 1] * (img.shape[0] - 1)).astype(int), (uv[:, 0] * (img.shape[1] - 1)).astype(int)]

    def save(self, path, quality=92):
        j = {"asset": {"version": "2.0", "generator": "redline tools/build_cars.py", "extras": self.j["asset"].get("extras", {})},
             "scene": 0, "scenes": [{"nodes": []}], "nodes": [], "meshes": [], "materials": [], "accessors": [],
             "bufferViews": [], "buffers": [{}], "textures": [], "images": [], "samplers": [{"magFilter": 9729, "minFilter": 9987}]}
        blob, known = bytearray(), {}

        def add(data):
            j["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data)})
            blob.extend(data + b"\0" * (-len(data) % 4))
            return len(j["bufferViews"]) - 1

        def texture(key):
            if key not in known:
                img = self.added[key] if isinstance(key, str) else self.picture(key)
                clear = img.mode in ("RGBA", "LA") and img.convert("RGBA").getchannel("A").getextrema()[0] < 255
                f = io.BytesIO()
                if clear:
                    img.convert("RGBA").save(f, "PNG", optimize=True)
                else:
                    img.convert("RGB").save(f, "JPEG", quality=quality, subsampling=0)
                j["images"].append({"bufferView": add(f.getvalue()), "mimeType": "image/png" if clear else "image/jpeg"})
                j["textures"].append({"source": len(j["images"]) - 1, "sampler": 0})
                known[key] = len(j["textures"]) - 1
            return known[key]

        def renumber(d):
            for k, v in d.items():
                if k.endswith("Texture") and isinstance(v, dict):
                    v["index"] = texture(v["index"])
                elif isinstance(v, dict):
                    renumber(v)

        numbers, hinges = {}, {}
        for name, hinge in dict.fromkeys((q.material, q.hinge) for q in self.parts):
            mat = json.loads(json.dumps(self.materials[name]))
            mat.pop("extensions", None)
            if name not in numbers:
                renumber(mat)
                numbers[name] = len(j["materials"])
                j["materials"].append(mat)
            ps = [q for q in self.parts if (q.material, q.hinge) == (name, hinge)]
            rows = np.concatenate([np.concatenate([q.p - (hinge[1] if hinge else 0), q.n, q.uv], 2).reshape(-1, 8) for q in ps]).astype("<f4")
            own, idx = np.unique(rows, axis=0, return_inverse=True)
            at = {}
            for key, part, kind in (("POSITION", own[:, :3], "VEC3"), ("NORMAL", own[:, 3:6], "VEC3"), ("TEXCOORD_0", own[:, 6:], "VEC2")):
                part = np.ascontiguousarray(part)
                j["accessors"].append({"bufferView": add(part.tobytes()), "componentType": 5126, "type": kind, "count": len(own)})
                if key == "POSITION":
                    j["accessors"][-1].update(min=part.min(0).tolist(), max=part.max(0).tolist())
                at[key] = len(j["accessors"]) - 1
            j["accessors"].append({"bufferView": add(idx.ravel().astype("<u4").tobytes()), "componentType": 5125, "type": "SCALAR", "count": idx.size})
            j["meshes"].append({"name": name, "primitives": [{"attributes": at, "indices": len(j["accessors"]) - 1, "material": numbers[name]}]})
            j["nodes"].append({"name": name + ("_" + hinge[0] if hinge else ""), "mesh": len(j["meshes"]) - 1})
            (hinges.setdefault(hinge, []) if hinge else j["scenes"][0]["nodes"]).append(len(j["nodes"]) - 1)
        for hinge, children in hinges.items():
            j["nodes"].append({"name": hinge[0], "translation": list(hinge[1]), "children": children})
            j["scenes"][0]["nodes"].append(len(j["nodes"]) - 1)
        j["buffers"][0]["byteLength"] = len(blob)
        write(path, {k: v for k, v in j.items() if v != []}, bytes(blob))
        print("%s: %d triangles, %.1f MB" % (path, sum(map(len, self.parts)), len(blob) / 1e6))


def pieces(part):
    """Numbers the pieces of a part that hang together: one number for every triangle."""
    _, at = np.unique(part.p.reshape(-1, 3).round(4), axis=0, return_inverse=True)
    at, up = at.reshape(-1, 3), np.arange(at.max() + 1)

    def root(i):
        while up[i] != i:
            up[i] = up[up[i]]
            i = up[i]
        return i
    for a, b, c in at:
        r = root(a)
        up[root(b)] = r
        up[root(c)] = r
    return np.unique([root(i) for i in at[:, 0]], return_inverse=True)[1]


def outer(part, hub_y, hub_z):
    """For every triangle, how far the piece it belongs to reaches from a wheel's middle. `hub_z`: front and rear."""
    w = pieces(part)
    z = np.where(part.mid[:, 2] < 0, hub_z[0], hub_z[1])
    r = np.hypot(part.p[..., 1] - hub_y, part.p[..., 2] - z[:, None]).max(1)
    return np.array([r[w == i].max() for i in range(w.max() + 1)])[w]


def patch(part, box, size, across=1, down=1, lift=0.006):
    """A small sheet just above the surface, over the piece of the picture in `box` (pixels of a picture `size` wide and high)."""
    u = np.linspace(box[0], box[2], across + 1) / size
    v = np.linspace(box[1], box[3], down + 1) / size
    at = {}
    a, b, c = part.uv[:, 0], part.uv[:, 1], part.uv[:, 2]
    det = (b - a)[:, 0] * (c - a)[:, 1] - (b - a)[:, 1] * (c - a)[:, 0]
    det = np.where(np.abs(det) < 1e-12, np.inf, det)
    for i, x in enumerate(u):
        for k, y in enumerate(v):
            d = np.array([x, y]) - a
            s = (d[:, 0] * (c - a)[:, 1] - d[:, 1] * (c - a)[:, 0]) / det
            t = ((b - a)[:, 0] * d[:, 1] - (b - a)[:, 1] * d[:, 0]) / det
            inside = np.where(np.isfinite(det), np.minimum(np.minimum(s, t), 1 - s - t), -np.inf)
            best = int(inside.argmax())
            w = np.array([1 - s[best] - t[best], s[best], t[best]])
            n = w @ part.n[best]
            n /= np.linalg.norm(n)
            at[i, k] = (w @ part.p[best] + n * lift, n, [x, y])
    p, n, uv = [], [], []
    for i in range(across):
        for k in range(down):
            for corner in (((i, k), (i + 1, k), (i + 1, k + 1)), ((i, k), (i + 1, k + 1), (i, k + 1))):
                q = [at[x] for x in corner]
                if np.dot(np.cross(q[1][0] - q[0][0], q[2][0] - q[0][0]), q[0][1]) < 0:
                    q = [q[0], q[2], q[1]]
                p.append([x[0] for x in q]), n.append([x[1] for x in q]), uv.append([x[2] for x in q])
    return Part(part.material, part.node, np.array(p), np.array(n), np.array(uv))
