#!/usr/bin/env python3
"""Makes knight.glb from KayKit's Knight.glb (CC0), with only the parts and animations the project uses.

    python3 trim_character.py path/to/Knight.glb

https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0
"""
import json
import struct
import sys
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent
# The names in the pack, and the standard names that the project uses.
ANIMATIONS = {
    "Idle": "idle", "Walking_A": "walk", "Running_A": "run", "1H_Melee_Attack_Slice_Diagonal": "attack",
    "Spellcast_Shoot": "cast", "Hit_A": "hit", "Blocking": "defend", "Death_A": "ko", "Cheer": "victory",
}
LOOPS = {"idle", "walk", "run", "defend", "victory"}
UNUSED_PARTS = {"1H_Sword_Offhand", "2H_Sword", "Badge_Shield", "Rectangle_Shield", "Spike_Shield"}

data = Path(sys.argv[1]).read_bytes()
size = struct.unpack("<I", data[12:16])[0]
gltf = json.loads(data[20:20 + size])
binary = data[28 + size:]

for node in gltf["nodes"]:
    if node.get("name") in UNUSED_PARTS:
        node.pop("mesh", None)
        node.pop("skin", None)
gltf["animations"] = [a for a in gltf["animations"] if a["name"] in ANIMATIONS]
for animation in gltf["animations"]:
    name = ANIMATIONS[animation["name"]]
    # Godot's importer reads the "-loop" ending.
    animation["name"] = name + ("-loop" if name in LOOPS else "")
# The texture is a file, so its import settings can be changed.
image = gltf["bufferViews"][gltf["images"][0]["bufferView"]]
start = image.get("byteOffset", 0)
(OUT / "textures/knight.png").write_bytes(binary[start:start + image["byteLength"]])
for key in ("images", "textures", "samplers"):
    gltf.pop(key, None)
gltf["materials"] = [{"name": "knight"}]

# Keep only what is still used.
meshes = sorted({n["mesh"] for n in gltf["nodes"] if "mesh" in n})
for node in gltf["nodes"]:
    if "mesh" in node:
        node["mesh"] = meshes.index(node["mesh"])
gltf["meshes"] = [gltf["meshes"][i] for i in meshes]
owners = []
for mesh in gltf["meshes"]:
    for primitive in mesh["primitives"]:
        owners += [(primitive["attributes"], key) for key in primitive["attributes"]] + [(primitive, "indices")]
owners += [(skin, "inverseBindMatrices") for skin in gltf["skins"]]
for animation in gltf["animations"]:
    for sampler in animation["samplers"]:
        owners += [(sampler, "input"), (sampler, "output")]
used = sorted({owner[key] for owner, key in owners})
for owner, key in owners:
    owner[key] = used.index(owner[key])
sizes = {5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4}
counts = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
out, views, accessors = b"", [], []
for index in used:
    accessor = gltf["accessors"][index]
    view = gltf["bufferViews"][accessor["bufferView"]]
    element = sizes[accessor["componentType"]] * counts[accessor["type"]]
    stride = view.get("byteStride", element)
    start = view.get("byteOffset", 0) + accessor.pop("byteOffset", 0)
    chunk = b"".join(binary[start + i * stride:start + i * stride + element] for i in range(accessor["count"]))
    new_view = {"buffer": 0, "byteOffset": len(out), "byteLength": len(chunk)}
    accessor["bufferView"] = len(views)
    views.append(new_view)
    accessors.append(accessor)
    out += chunk + b"\0" * (-len(chunk) % 4)
gltf |= {"accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(out)}]}

document = json.dumps(gltf, separators=(",", ":")).encode()
document += b" " * (-len(document) % 4)
with open(OUT / "knight.glb", "wb") as file:
    file.write(struct.pack("<4sII", b"glTF", 2, 28 + len(document) + len(out)))
    file.write(struct.pack("<I4s", len(document), b"JSON") + document)
    file.write(struct.pack("<I4s", len(out), b"BIN\0") + out)
print("Parts:", [n["name"] for n in gltf["nodes"] if "mesh" in n], "Bytes:", 28 + len(document) + len(out))
