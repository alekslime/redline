#!/usr/bin/env python3
"""Makes the cars' .glb files from the downloaded models: real size, centred on the wheels, and without parts nobody sees.
Usage: tools/prepare_cars.py <folder with the downloads> [name, name, ...]. Run it in the project folder.

The meshes and pictures themselves are not touched; only the description in the file changes. Pictures that
only the removed parts used are left out."""
import os
import json, math, struct, sys
import detail_twingo

# download -> (file here, materials to leave out)
CARS = {
    # The model brings its own photo stage
    "bmw_m3_gtr_e46_street_acschnitzer_blackedition": ("bmw_m3_gtr", {"floor", "back", "carshadow", "playboy", "nurburgring", "mats"}),
    "hoonicorn_ken_block": ("hoonicorn", set()),
    # A whole engine under a bonnet that never opens
    "2024_ford_f-150_raptor_r": ("ford_raptor_r", {"RaptorENG_Plastic", "RaptorMETAL_ENG", "RaptorENG_T", "Raptorcaalb"}),
    "mini_car_low-poly": ("smart_fortwo", set()),
    "renault_twingo": ("renault_twingo", set()),
    # The F40 in two versions: the LB-Works body is the car, the police car a livery that swaps the whole model
    "lb-works_ferrari_f40_-__free": ("ferrari_f40", set()),
    "1987_ferrari_f40_-_patrol": ("ferrari_f40_patrol", set()),
    "2002_ferrari_enzo": ("ferrari_enzo", set()),
    "2018_dodge_challenger_srt_demon": ("dodge_demon", set()),
    "2015_mercedes-benz_s65_amg_coupe": ("mercedes_s65", set()),
    "mercedes-amg_gt3_red_bull_racing": ("mercedes_amg_gt3", {"WorldGridMaterial"}),
    "dodge_charger_srt_hellcat__high_quality": ("dodge_charger_hellcat", set()),
    "2001_toyota_corolla_runx": ("toyota_corolla_runx", set()),
    "2011_bugatti_veyron_16.4_super_sport": ("bugatti_veyron", set()),
    "mitsubishi_lancer_evo_ix__www.vecarz.com": ("mitsubishi_evo9", set()),
    "2013_dodge_srt_viper_gts_-_patrol": ("dodge_viper_patrol", set()),
    "1997_veilside_fortune_mazda_rx-7_fd_tokyo_drift": ("mazda_rx7_veilside", set()),
    "2025_xiaomi_su7_ultra": ("xiaomi_su7_ultra", set()),
    "vehicle_blue_train_bentley": ("bentley_blue_train", set()),
    "1999_pagani_zonda_c12": ("pagani_zonda_c12", set()),
    "ferrari_296_challenge_2024__www.vecarz.com": ("ferrari_296_challenge", set()),
    "lamborghini_countach_lpi_800-4": ("lamborghini_countach", set()),
    "porsche_911930_turbo_1975__www.vecarz.com": ("porsche_930_turbo", set()),
    "ligier_js2_r__www.vecarz.com": ("ligier_js2_r", set()),
    "infiniti_q50_btcc__www.vecarz.com": ("infiniti_q50_btcc", set()),
    "1953_chevrolet_corvette": ("chevrolet_corvette_1953", set()),
    "rachels_nissan_350z_nfs_underground_2": ("nissan_350z_rachel", set()),
    "free_lancia_delta_hf_integrale_evo_2": ("lancia_delta_integrale", set()),
    "free_bmw_m3_e30": ("bmw_m3_e30", set()),
    "nissan_skyline_r34_gt-r": ("nissan_skyline_r34", set()),
}
# Models whose material names say nothing (or one name serves several parts): renamed before anything else, so the
# car's file can find its tyres, paint and lamps. Old name -> new name.
RENAME = {
    "lamborghini_countach": {"Material.021_79": "countach_tyre", "Material.021_74": "countach_tyre"},
    "infiniti_q50_btcc": {"mat_2": "q50_tyre"},
    "nissan_skyline_r34": {"Material.010": "r34_tyre", "Material.012": "r34_rim", "Material.001": "r34_paint",
                           "Material.015": "r34_tail", "Material": "r34_head_glass", "Material.006": "r34_glass"},
}
# Parts that share a material with the wheels but do not turn with them (the Bentley's spare wheels on its wings):
# material -> (new material for them, test on where a triangle's middle is, as the model stands before resizing)
SPLIT = {"bentley_blue_train": ("Wheels", "Wheels_spare", lambda x, y, z: -1.3 < z < 0.5)}
# Models built with z up: turned this many degrees about the sideways axis first, so they stand on their wheels
PITCH = {"bentley_blue_train": -90.0}
# Models that lie along x: turned this many degrees about the upright axis first, so their length runs along z
TURN = {"mercedes_amg_gt3": 90.0}
# Real wheelbase in metres, and the tyre material it is measured by
SIZE = {"bmw_m3_gtr": (2.731, "tireprotector"), "hoonicorn": (2.743, "Tire"), "ford_raptor_r": (3.692, "tire"),
        "smart_fortwo": (1.812, "Pneus"), "renault_twingo": (2.347, "object_0"),
        "ferrari_f40": (2.450, "Tires"), "ferrari_f40_patrol": (2.450, "tire"),
        "ferrari_enzo": (2.650, "Ferrari_Enzo_2002_Wheel1A_3D_3DWheel1A_Material"),
        "dodge_demon": (2.946, "dDodge_ChallengerSRTDemonRewardRecycled_2018_Wheel1A_3D__ccf7a3f1"),
        "mercedes_s65": (2.945, "wMercedesAMG_S63CoupeRewardRecycled_2020_Wheel1A_3D_3DWh_c96cb19"),
        "mercedes_amg_gt3": (2.630, "MI_Mercedes_AMG_GT3_Evo_Tyre_Inst"), "dodge_charger_hellcat": (3.052, "pzero_black"),
        "toyota_corolla_runx": (2.600, "tyre1"), "bugatti_veyron": (2.710, "tire"), "mitsubishi_evo9": (2.625, "tyre_good_year"),
        "dodge_viper_patrol": (2.510, "Tire"), "mazda_rx7_veilside": (2.425, "ext_tyres"),
        "xiaomi_su7_ultra": (3.000, "tire"), "bentley_blue_train": (3.560, "Wheels"), "pagani_zonda_c12": (2.730, "EXT_Gomme.007"),
        "ferrari_296_challenge": (2.600, "Wheels_GT3"), "lamborghini_countach": (2.700, "countach_tyre"),
        "porsche_930_turbo": (2.272, "930_tire"), "ligier_js2_r": (2.480, "TIRE_TREAD"), "infiniti_q50_btcc": (2.850, "q50_tyre"),
        "chevrolet_corvette_1953": (2.591, "tire"), "nissan_350z_rachel": (2.650, "Nissan_350ZRocketBunnyV2_2003_Wheel1A_3D_3DWheel3A_Material"),
        "lancia_delta_integrale": (2.480, "Tire"), "bmw_m3_e30": (2.565, "BMW_E30_M3_TIRE"), "nissan_skyline_r34": (2.665, "r34_tyre")}


def read(path):
    f = open(path, "rb").read()
    n = struct.unpack("<I", f[12:16])[0]
    return json.loads(f[20:20 + n]), f[28 + n:]


def write(path, j, blob):
    while len(blob) % 4:
        blob += b"\0"
    head = json.dumps(j, separators=(",", ":")).encode()
    head += b" " * (-len(head) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(head) + len(blob)))
        f.write(struct.pack("<II", len(head), 0x4E4F534A) + head)
        f.write(struct.pack("<II", len(blob), 0x004E4942) + blob)


def mul(a, b):
    return [sum(a[k * 4 + r] * b[c * 4 + k] for k in range(4)) for c in range(4) for r in range(4)]


def local(n):
    if "matrix" in n:
        return n["matrix"]
    x, y, z, w = n.get("rotation", [0, 0, 0, 1])
    s, t = n.get("scale", [1, 1, 1]), n.get("translation", [0, 0, 0])
    r = [1 - 2 * (y * y + z * z), 2 * (x * y + z * w), 2 * (x * z - y * w), 2 * (x * y - z * w), 1 - 2 * (x * x + z * z),
         2 * (y * z + x * w), 2 * (x * z + y * w), 2 * (y * z - x * w), 1 - 2 * (x * x + y * y)]
    return sum(([r[c * 3 + k] * s[c] for k in range(3)] + [0] for c in range(3)), []) + list(t) + [1]


def places(j):
    """Every mesh node with its place in the world."""
    out, todo = [], [(i, [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]) for i in j["scenes"][j.get("scene", 0)]["nodes"]]
    while todo:
        i, up = todo.pop()
        m = mul(up, local(j["nodes"][i]))
        if "mesh" in j["nodes"][i]:
            out.append((j["nodes"][i]["mesh"], m))
        todo += [(c, m) for c in j["nodes"][i].get("children", [])]
    return out


def points(j, blob, material):
    """The z and y of every corner of a material, in the world."""
    for mesh, m in places(j):
        for p in j["meshes"][mesh]["primitives"]:
            if j["materials"][p["material"]]["name"] != material:
                continue
            a = j["accessors"][p["attributes"]["POSITION"]]
            v = j["bufferViews"][a["bufferView"]]
            at = v.get("byteOffset", 0) + a.get("byteOffset", 0)
            for i in range(a["count"]):
                x, y, z = struct.unpack_from("<3f", blob, at + i * v.get("byteStride", 12))
                yield (m[0] * x + m[4] * y + m[8] * z + m[12], m[1] * x + m[5] * y + m[9] * z + m[13],
                       m[2] * x + m[6] * y + m[10] * z + m[14])


def indices(j, blob, p):
    a = j["accessors"][p["indices"]]
    v = j["bufferViews"][a["bufferView"]]
    size, kind = {5121: (1, "B"), 5123: (2, "H"), 5125: (4, "I")}[a["componentType"]]
    return struct.unpack_from("<%d%s" % (a["count"], kind), blob, v.get("byteOffset", 0) + a.get("byteOffset", 0))


def own_points(j, blob):
    """Some models keep the points of all parts in one list that every part carries. Each part gets only its own."""
    blob = bytearray(blob)
    def add(data, accessor):
        j["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data)})
        blob.extend(data + b"\0" * (-len(data) % 4))
        j["accessors"].append({**accessor, "bufferView": len(j["bufferViews"]) - 1, "byteOffset": 0})
        return len(j["accessors"]) - 1
    for m in j["meshes"]:
        for p in m["primitives"]:
            if "indices" not in p:
                continue
            idx = indices(j, blob, p)
            used = sorted(set(idx))
            if len(used) > 0.7 * j["accessors"][p["attributes"]["POSITION"]]["count"]:
                continue
            new = {old: i for i, old in enumerate(used)}
            for name, number in p["attributes"].items():
                a = dict(j["accessors"][number])
                v = j["bufferViews"][a["bufferView"]]
                size = {"VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]] * {5126: 4, 5123: 2, 5121: 1}[a["componentType"]]
                at, step = v.get("byteOffset", 0) + a.get("byteOffset", 0), v.get("byteStride", size)
                data = b"".join(bytes(blob[at + i * step:at + i * step + size]) for i in used)
                a["count"] = len(used)
                if name == "POSITION":
                    pts = list(struct.iter_unpack("<3f", data))
                    a["min"], a["max"] = [min(q[k] for q in pts) for k in range(3)], [max(q[k] for q in pts) for k in range(3)]
                p["attributes"][name] = add(data, a)
            p["indices"] = add(struct.pack("<%dI" % len(idx), *(new[i] for i in idx)),
                    {"componentType": 5125, "type": "SCALAR", "count": len(idx)})
    return bytes(blob)


def split(j, blob, material, new_name, test):
    """Gives the copies of a part that pass `test` (on the middle of each copy, as the model stands before resizing)
    a material of their own. The Bentley's wheels are one mesh placed six times: four to roll, two spares."""
    old = next(i for i, m in enumerate(j["materials"]) if m.get("name") == material)
    j["materials"].append({**j["materials"][old], "name": new_name})
    new = len(j["materials"]) - 1
    todo = [(i, [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]) for i in j["scenes"][j.get("scene", 0)]["nodes"]]
    while todo:
        i, up = todo.pop()
        node = j["nodes"][i]
        m = mul(up, local(node))
        todo += [(c, m) for c in node.get("children", [])]
        if "mesh" not in node:
            continue
        prims = j["meshes"][node["mesh"]]["primitives"]
        if not any(p.get("material") == old for p in prims):
            continue
        lo, hi = None, None
        for p in prims:
            a = j["accessors"][p["attributes"]["POSITION"]]
            for c in (a["min"], a["max"]):
                w = [m[0] * c[0] + m[4] * c[1] + m[8] * c[2] + m[12], m[1] * c[0] + m[5] * c[1] + m[9] * c[2] + m[13],
                     m[2] * c[0] + m[6] * c[1] + m[10] * c[2] + m[14]]
                lo = w if lo is None else [min(lo[k], w[k]) for k in range(3)]
                hi = w if hi is None else [max(hi[k], w[k]) for k in range(3)]
        if test(*[(lo[k] + hi[k]) / 2 for k in range(3)]):
            j["meshes"].append({**j["meshes"][node["mesh"]], "primitives": [
                {**p, "material": new} if p.get("material") == old else p for p in prims]})
            node["mesh"] = len(j["meshes"]) - 1
    return blob


def measure(j, blob, material):
    """Wheelbase, track, radius, hub height and the middle between the wheels, as the model has them."""
    pts = list(points(j, blob, material))
    mid = (min(p[2] for p in pts) + max(p[2] for p in pts)) / 2
    front, rear = [p for p in pts if p[2] < mid], [p for p in pts if p[2] >= mid]
    hub = lambda q, k: (min(p[k] for p in q) + max(p[k] for p in q)) / 2
    centre = hub(front, 0)
    half = [p for p in front if p[0] > centre]
    return (hub(rear, 2) - hub(front, 2), 2 * (hub(half, 0) - centre),
            (max(p[1] for p in front) - min(p[1] for p in front)) / 2, hub(front, 1),
            (hub(front, 2) + hub(rear, 2)) / 2, centre)


def prune(j, blob):
    """Leaves out pictures, meshes' numbers and everything else nothing points at any more."""
    used_mat = {p["material"] for m in j["meshes"] for p in m["primitives"] if "material" in p}
    def textures(d):
        if isinstance(d, dict):
            for k, v in d.items():
                if k.endswith("exture") and isinstance(v, dict) and "index" in v:
                    yield v["index"]
                yield from textures(v)
    used_tex = {t for i in used_mat for t in textures(j["materials"][i])}
    used_img = {j["textures"][t].get("source") for t in used_tex}
    used_acc = {a for m in j["meshes"] for p in m["primitives"] for a in [p.get("indices"), *p["attributes"].values()] if a is not None}
    keep = {j["accessors"][a]["bufferView"] for a in used_acc} | {j["images"][i]["bufferView"] for i in used_img if i is not None}
    # A one-pixel picture keeps the numbering right where a picture is no longer needed
    dot = bytes.fromhex("89504e470d0a1a0a0000000d49484452000000010000000108060000001f15c4890000000d49444154789c6360606060000000050001a5f645400000000049454e44ae426082")
    out, n = bytearray(), {}
    for i, v in enumerate(j["bufferViews"]):
        at = v.get("byteOffset", 0)
        data = blob[at:at + v["byteLength"]] if i in keep else dot
        v["byteOffset"], v["byteLength"] = len(out), len(data)
        out += data + b"\0" * (-len(data) % 4)
        if i not in keep:
            v.pop("byteStride", None)
    for i, im in enumerate(j.get("images", [])):
        if i not in used_img:
            im["mimeType"] = "image/png"
    for i, a in enumerate(j["accessors"]):
        if i not in used_acc:
            a.update(count=1, componentType=5121, type="SCALAR")
            a.pop("min", None), a.pop("max", None), a.pop("byteOffset", None)
    j["buffers"][0]["byteLength"] = len(out)
    return bytes(out)


def main(folder, only=()):
    for source, (name, leave_out) in CARS.items():
        if only and name not in only:
            continue
        j, blob = read(f"{folder}/{source}.glb")
        for m in j["materials"]:
            m["name"] = RENAME.get(name, {}).get(m.get("name"), m.get("name"))
        names = [m.get("name") for m in j["materials"]]
        for node in j["nodes"]:
            if "mesh" in node:
                mesh = j["meshes"][node["mesh"]]
                mesh["primitives"] = [p for p in mesh["primitives"] if names[p["material"]] not in leave_out]
                if not mesh["primitives"]:
                    del node["mesh"]
        kept = sorted({n["mesh"] for n in j["nodes"] if "mesh" in n})
        for node in j["nodes"]:
            if "mesh" in node:
                node["mesh"] = kept.index(node["mesh"])
        j["meshes"] = [j["meshes"][i] for i in kept]
        # Bones and animations: a car needs neither, and prune() would leave them pointing at nothing
        for node in j["nodes"]:
            node.pop("skin", None)
        j.pop("skins", None)
        j.pop("animations", None)
        blob = own_points(j, blob)
        if name in PITCH:
            a = math.radians(PITCH[name]) / 2
            scene = j["scenes"][j.get("scene", 0)]
            j["nodes"].append({"name": "pitch", "rotation": [math.sin(a), 0, 0, math.cos(a)], "children": scene["nodes"]})
            scene["nodes"] = [len(j["nodes"]) - 1]
        if name in SPLIT:
            blob = split(j, blob, *SPLIT[name])
        if name in TURN:
            a = math.radians(TURN[name]) / 2
            scene = j["scenes"][j.get("scene", 0)]
            j["nodes"].append({"name": "turn", "rotation": [0, math.sin(a), 0, math.cos(a)], "children": scene["nodes"]})
            scene["nodes"] = [len(j["nodes"]) - 1]
        wheelbase, tyre = SIZE[name]
        now = measure(j, blob, tyre)
        k = wheelbase / now[0]
        print(name, "scale %.4f wheelbase %.3f track %.3f radius %.4f hub %.4f middle %.3f side %.3f" % (k, *[v * k for v in now]))
        scene = j["scenes"][j.get("scene", 0)]
        j["nodes"].append({"name": "size", "scale": [k] * 3, "translation": [-now[5] * k, 0, -now[4] * k], "children": scene["nodes"]})
        scene["nodes"] = [len(j["nodes"]) - 1]
        if name == "renault_twingo":
            blob = detail_twingo.finish(j, blob, sys.modules[__name__])
        blob = prune(j, blob)
        os.makedirs(f"models/cars/{name}", exist_ok=True)
        write(f"models/cars/{name}/{name}.glb", j, blob)
        print("  %.1f MB" % (len(blob) / 1e6))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2:])
