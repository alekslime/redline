#!/usr/bin/env python3
"""Makes spa.glb from the download: python3 tools/fix_spa.py <circuit_de_spa-francorchamps_2022_layout.glb>

Paints over the sponsor boards (tools/spa_boards.py). Nothing else changes. The binary part is laid out again,
so the old pictures are gone from the file and not only unused."""
import json, os, struct, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import spa_boards

OUT = "models/tracks/spa/spa.glb"

src = open(sys.argv[1], "rb").read()
jl, = struct.unpack_from("<I", src, 12); j = json.loads(src[20:20 + jl])
bl, = struct.unpack_from("<I", src, 20 + jl); B = src[28 + jl:28 + jl + bl]

swap = {j["images"][n]["bufferView"]: n for n in spa_boards.BOARDS}
fresh = bytearray()
for k, v in enumerate(j["bufferViews"]):
    o = v.get("byteOffset", 0); blob = bytes(B[o:o + v["byteLength"]])
    if k in swap: blob = spa_boards.paint(swap[k], blob)
    while len(fresh) % 4: fresh.append(0)
    v["byteOffset"] = len(fresh); v["byteLength"] = len(blob); fresh.extend(blob)
while len(fresh) % 4: fresh.append(0)
j["buffers"][0]["byteLength"] = len(fresh)
js = json.dumps(j, separators=(",", ":")).encode()
js += b" " * (-len(js) % 4)
out = struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(fresh)) + struct.pack("<II", len(js), 0x4E4F534A) + js \
    + struct.pack("<II", len(fresh), 0x004E4942) + bytes(fresh)
os.makedirs(os.path.dirname(OUT), exist_ok=True)
open(OUT, "wb").write(out)
print("wrote", OUT, len(out) // 1000000, "MB")
