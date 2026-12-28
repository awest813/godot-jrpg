#!/usr/bin/env python3
"""Makes the demo characters from two CC0 packs of KayKit, with only the parts and animations the project uses.

    python3 make_characters.py path/to/adventurers/Characters/gltf path/to/skeletons

https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0
https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Skeletons-1.0 (the folder with Characters and Assets)

Every character gets the same animation names. See CharacterVisual3D. Needs Pillow.
"""
import io
import json
import struct
import sys
from pathlib import Path

from PIL import Image

OUT = Path(__file__).resolve().parent.parent
# The standard names, and the animations of the packs. A character can replace some.
ANIMATIONS = {
    "idle": "Idle", "walk": "Walking_A", "run": "Running_A", "attack": "1H_Melee_Attack_Slice_Diagonal",
    "cast": "Spellcast_Shoot", "item": "Use_Item", "hit": "Hit_A", "defend": "Blocking", "ko": "Death_A", "victory": "Cheer",
}
# Only for people.
HERO = {"sit": "Sit_Floor_Idle"}
# Only for the ones who fight.
BATTLE = {"attack_2": "1H_Melee_Attack_Slice_Horizontal", "block": "Block_Hit", "dodge": "Dodge_Backward",
          "get_up": "Lie_StandUp", "cast_long": "Spellcast_Long"}
LOOPS = {"idle", "battle_idle", "walk", "run", "defend", "victory", "sit"}
SKELETON = BATTLE | {"entrance": "Skeletons_Awaken_Standing", "walk": "Walking_D_Skeletons", "battle_idle": "Idle_Combat", "ko": "Death_C_Skeletons"}
TEXTURE_SIZE = 512

# name: (file, texture, parts to remove, weapons to add, animations to replace)
HEROES = {
    "knight": ("Knight", "knight", ["1H_Sword_Offhand", "2H_Sword", "Badge_Shield", "Rectangle_Shield", "Spike_Shield"],
               BATTLE | {"bash": "Block_Attack"}),
    "barbarian": ("Barbarian", "barbarian", ["1H_Axe", "1H_Axe_Offhand", "Barbarian_Round_Shield", "Mug"],
                  BATTLE | {"attack": "2H_Melee_Attack_Chop", "attack_2": "2H_Melee_Attack_Slice", "spin": "2H_Melee_Attack_Spin",
                            "battle_idle": "2H_Melee_Idle"}),
    "mage": ("Mage", "mage", ["1H_Wand", "Spellbook", "Spellbook_open"], BATTLE | {"attack": "1H_Melee_Attack_Chop"}),
    "rogue": ("Rogue", "rogue", ["1H_Crossbow", "2H_Crossbow", "Throwable"],
              BATTLE | {"attack": "Dualwield_Melee_Attack_Slice", "attack_2": "Dualwield_Melee_Attack_Chop",
                        "stab": "Dualwield_Melee_Attack_Stab"}),
    # Without weapons, for the people of the town.
    "traveler": ("Rogue_Hooded", "rogue", ["1H_Crossbow", "2H_Crossbow", "Throwable", "Knife", "Knife_Offhand"], {}),
    "villager": ("Barbarian", "barbarian", ["1H_Axe", "1H_Axe_Offhand", "2H_Axe", "Barbarian_Round_Shield", "Barbarian_Hat",
                 "Barbarian_Cape", "Mug"], {}),
    "scholar": ("Mage", "mage", ["1H_Wand", "2H_Staff", "Spellbook", "Mage_Hat"], {}),
}
SKELETONS = {
    "skeleton_minion": ("Skeleton_Minion", {"handslot.r": "Skeleton_Blade"}, {}),
    "skeleton_rogue": ("Skeleton_Rogue", {"handslot.r": "Skeleton_Blade", "handslot.l": "Skeleton_Blade"},
                       {"attack": "Dualwield_Melee_Attack_Slice", "attack_2": "Dualwield_Melee_Attack_Chop"}),
    "skeleton_mage": ("Skeleton_Mage", {"handslot.r": "Skeleton_Staff"}, {"attack": "1H_Melee_Attack_Chop"}),
    "skeleton_warrior": ("Skeleton_Warrior", {"handslot.r": "Skeleton_Axe", "handslot.l": "Skeleton_Shield_Large_A"},
                         {"attack": "1H_Melee_Attack_Chop", "entrance": "Taunt", "taunt": "Taunt",
                          "slam": "1H_Melee_Attack_Jump_Chop"}),
}
SIZES = {5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4}
COUNTS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def read_glb(path):
    data = path.read_bytes()
    size = struct.unpack("<I", data[12:16])[0]
    return json.loads(data[20:20 + size]), data[28 + size:]


def add_weapon(gltf, binary, path, slot):
    """Puts the mesh of a .gltf file in a hand."""
    weapon = json.loads(path.read_text())
    binary += b"\0" * (-len(binary) % 4)
    for view in weapon["bufferViews"]:
        view["byteOffset"] = view.get("byteOffset", 0) + len(binary)
    views, accessors = len(gltf["bufferViews"]), len(gltf["accessors"])
    for accessor in weapon["accessors"]:
        accessor["bufferView"] += views
    primitives = weapon["meshes"][0]["primitives"]
    for primitive in primitives:
        primitive["attributes"] = {key: index + accessors for key, index in primitive["attributes"].items()}
        primitive["indices"] += accessors
        primitive["material"] = 0
    gltf["bufferViews"] += weapon["bufferViews"]
    gltf["accessors"] += weapon["accessors"]
    gltf["meshes"].append({"name": f"{path.stem}_{slot[-1]}", "primitives": primitives})
    parent = next(n for n in gltf["nodes"] if n.get("name") == slot)
    parent.setdefault("children", []).append(len(gltf["nodes"]))
    gltf["nodes"].append({"name": f"{path.stem}_{slot[-1]}", "mesh": len(gltf["meshes"]) - 1})
    return binary + (path.parent / weapon["buffers"][0]["uri"]).read_bytes()


def make(name, source, texture, removed=(), weapons={}, animations={}):
    gltf, binary = read_glb(source)
    for slot, path in weapons.items():
        binary = add_weapon(gltf, binary, path, slot)

    for node in gltf["nodes"]:
        if node.get("name") in removed:
            node.pop("mesh", None)
            node.pop("skin", None)
    # Godot's importer reads the "-loop" ending.
    sources = {a["name"]: a for a in gltf["animations"]}
    gltf["animations"] = []
    for new_name, old_name in (ANIMATIONS | animations).items():
        animation = json.loads(json.dumps(sources[old_name]))
        animation["name"] = new_name + ("-loop" if new_name in LOOPS else "")
        gltf["animations"].append(animation)
        # The controls of the animator don't move any vertex.
        samplers = []
        channels = []
        for channel in animation["channels"]:
            bone = gltf["nodes"][channel["target"]["node"]].get("name", "")
            if "IK" in bone or "control" in bone:
                continue
            samplers.append(animation["samplers"][channel["sampler"]])
            channels.append(channel | {"sampler": len(samplers) - 1})
        animation["samplers"], animation["channels"] = samplers, channels

    # The texture is a file, so its import settings can be changed.
    image = gltf["bufferViews"][gltf["images"][0]["bufferView"]]
    start = image.get("byteOffset", 0)
    picture = Image.open(io.BytesIO(binary[start:start + image["byteLength"]])).convert("RGB")
    picture.resize((TEXTURE_SIZE, TEXTURE_SIZE), Image.Resampling.BOX).save(OUT / f"textures/{texture}.png", optimize=True)
    for key in ("images", "textures", "samplers"):
        gltf.pop(key, None)
    gltf["materials"] = [{"name": texture}, {"name": "glow"}][:len(gltf["materials"])]

    # Keep only what is still used.
    meshes = sorted({n["mesh"] for n in gltf["nodes"] if "mesh" in n})
    for node in gltf["nodes"]:
        if "mesh" in node:
            node["mesh"] = meshes.index(node["mesh"])
    gltf["meshes"] = [gltf["meshes"][i] for i in meshes]
    owners = []
    triangles = 0
    for mesh in gltf["meshes"]:
        for primitive in mesh["primitives"]:
            triangles += gltf["accessors"][primitive["indices"]]["count"] // 3
            owners += [(primitive["attributes"], key) for key in primitive["attributes"]] + [(primitive, "indices")]
    owners += [(skin, "inverseBindMatrices") for skin in gltf["skins"]]
    for animation in gltf["animations"]:
        for sampler in animation["samplers"]:
            owners += [(sampler, "input"), (sampler, "output")]
    used = sorted({owner[key] for owner, key in owners})
    for owner, key in owners:
        owner[key] = used.index(owner[key])
    out, views, accessors = b"", [], []
    for index in used:
        accessor = gltf["accessors"][index]
        view = gltf["bufferViews"][accessor["bufferView"]]
        element = SIZES[accessor["componentType"]] * COUNTS[accessor["type"]]
        stride = view.get("byteStride", element)
        start = view.get("byteOffset", 0) + accessor.pop("byteOffset", 0)
        chunk = b"".join(binary[start + i * stride:start + i * stride + element] for i in range(accessor["count"]))
        accessor["bufferView"] = len(views)
        views.append({"buffer": 0, "byteOffset": len(out), "byteLength": len(chunk)})
        accessors.append(accessor)
        out += chunk + b"\0" * (-len(chunk) % 4)
    gltf |= {"accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(out)}]}

    document = json.dumps(gltf, separators=(",", ":")).encode()
    document += b" " * (-len(document) % 4)
    with open(OUT / f"{name}.glb", "wb") as file:
        file.write(struct.pack("<4sII", b"glTF", 2, 28 + len(document) + len(out)))
        file.write(struct.pack("<I4s", len(document), b"JSON") + document)
        file.write(struct.pack("<I4s", len(out), b"BIN\0") + out)
    print(f"{name}: {triangles} triangles, {(28 + len(document) + len(out)) // 1024} KB")


heroes, skeletons = Path(sys.argv[1]), Path(sys.argv[2])
for name, (file, texture, removed, animations) in HEROES.items():
    make(name, heroes / f"{file}.glb", texture, removed, animations=HERO | animations)
for name, (file, weapons, animations) in SKELETONS.items():
    make(name, skeletons / f"Characters/gltf/{file}.glb", "skeleton", animations=SKELETON | animations,
         weapons={slot: skeletons / f"Assets/gltf/{weapon}.gltf" for slot, weapon in weapons.items()})
