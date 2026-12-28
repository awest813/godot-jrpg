#!/usr/bin/env python3
"""Makes the models of the demo's weapons and shields from the CC0 pack of KayKit.

    python3 make_weapons.py path/to/adventurers/Assets/gltf

https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0

They use the textures of the characters, so the material keeps the name of the character. Each one is turned
and moved the way the characters of the pack hold it.
"""
import json
import struct
import sys
from pathlib import Path

OUT = Path(__file__).resolve().parents[2] / "weapons"
WEAPONS = ["sword_1handed", "sword_2handed_color", "axe_1handed", "axe_2handed", "staff", "wand", "dagger"]
SHIELDS = ["shield_round", "shield_square"]

source = Path(sys.argv[1])
OUT.mkdir(exist_ok=True)
for name in WEAPONS + SHIELDS:
    gltf = json.loads((source / f"{name}.gltf").read_text())
    binary = (source / gltf["buffers"][0]["uri"]).read_bytes()
    binary += b"\0" * (-len(binary) % 4)
    gltf["buffers"] = [{"byteLength": len(binary)}]
    gltf["materials"] = [{"name": gltf["materials"][0]["name"].removesuffix("_texture")}]
    for key in ("images", "textures", "samplers"):
        gltf.pop(key, None)
    gltf["nodes"][0] |= {"translation": [0, 0.017, 0.156]} if name in SHIELDS else {"rotation": [0, 1, 0, 0], "translation": [0, 0.033, 0]}
    document = json.dumps(gltf, separators=(",", ":")).encode()
    document += b" " * (-len(document) % 4)
    with open(OUT / f"{name}.glb", "wb") as file:
        file.write(struct.pack("<4sII", b"glTF", 2, 28 + len(document) + len(binary)))
        file.write(struct.pack("<I4s", len(document), b"JSON") + document)
        file.write(struct.pack("<I4s", len(binary), b"BIN\0") + binary)
    print(name, 28 + len(document) + len(binary))
