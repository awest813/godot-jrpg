#!/usr/bin/env python3
"""Makes horse.glb and its texture: a horse with a saddle, as chunky as the characters of the demo.

    python3 make_horse.py

It is made of tubes: rings along a path, each one held by one or two bones. Needs numpy and Pillow.
Looks to +Z and stands on the origin. The bone "saddle" is where the rider sits.
"""
import json
import struct
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parent.parent
SIDES = 10
FPS = 30
TAU = 2 * np.pi

# name: (parent, place)
BONES = {
    "root": (None, (0, 0, 0)),
    "body": ("root", (0, 0.95, 0)),
    "saddle": ("body", (0, 1.2, -0.02)),
    "neck": ("body", (0, 1.08, 0.46)),
    "neck_top": ("neck", (0, 1.4, 0.68)),
    "head": ("neck_top", (0, 1.64, 0.8)),
    "tail": ("body", (0, 1.1, -0.66)),
    "tail_end": ("tail", (0, 0.86, -0.86)),
}
LEGS = {"front.l": (0.17, 0.44), "front.r": (-0.17, 0.44), "back.l": (0.18, -0.46), "back.r": (-0.18, -0.46)}
for leg, (x, z) in LEGS.items():
    BONES[f"upper_{leg}"] = ("body", (x, 0.86, z))
    BONES[f"lower_{leg}"] = (f"upper_{leg}", (x, 0.44, z + (0.0 if "front" in leg else -0.05)))
    BONES[f"hoof_{leg}"] = (f"lower_{leg}", (x, 0.14, z + 0.01))
NAMES = list(BONES)

# The cells of the texture: the colour at the start and at the end.
CELLS = {
    "coat": ((150, 88, 48), (128, 70, 38)), "belly": ((168, 108, 66), (150, 92, 54)), "mane": ((60, 38, 32), (38, 24, 24)),
    "hoof": ((66, 54, 50), (44, 36, 36)), "white": ((238, 228, 212), (214, 198, 180)), "leather": ((112, 62, 34), (74, 40, 26)),
    "cloth": ((176, 44, 48), (130, 28, 40)), "gold": ((236, 186, 84), (190, 134, 52)), "eye": ((34, 24, 30), (22, 16, 22)),
    "sock": ((128, 70, 38), (84, 48, 32)),
}
CELL = 32
COLUMNS = 4

positions, normals, uvs, colours, joints, weights, indices = [], [], [], [], [], [], []


def make_texture():
    picture = np.zeros((128, 128, 3))
    random = np.random.default_rng(7)
    for i, (start, end) in enumerate(CELLS.values()):
        x, y = i % COLUMNS * CELL, i // COLUMNS * CELL
        t = np.linspace(0, 1, CELL)[:, None, None]
        cell = np.array(start) * (1 - t) + np.array(end) * t + np.zeros((CELL, CELL, 3))
        # Short strokes, like a painted coat.
        strokes = np.repeat(random.normal(0, 1, (CELL // 4, CELL)), 4, 0)
        picture[y:y + CELL, x:x + CELL] = cell * (1 + 0.05 * strokes[..., None])
    Image.fromarray(np.clip(picture, 0, 255).astype(np.uint8)).save(OUT / "textures/horse.png", optimize=True)


def add(points, faces, uv, hold, dark=1.0):
    """`hold` has the bones of each point: a list of dictionaries."""
    points, faces = np.array(points, float), np.array(faces)
    normal = np.zeros_like(points)
    corners = points[faces]
    flat = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
    for k in range(3):
        np.add.at(normal, faces[:, k], flat)
    # Points in the same place share their light.
    _, same = np.unique(points.round(4), axis=0, return_inverse=True)
    total = np.zeros((same.max() + 1, 3))
    np.add.at(total, same.ravel(), normal)
    normal = total[same.ravel()]
    normal /= np.maximum(np.linalg.norm(normal, axis=1, keepdims=True), 1e-9)
    start = sum(map(len, positions))
    positions.append(points)
    normals.append(normal)
    uvs.append(np.array(uv))
    # Darker below, and between the legs.
    light = np.clip(0.8 + 0.2 * normal[:, 1], 0.55, 1) * dark
    light *= np.where((np.abs(points[:, 0]) < 0.12) & (points[:, 1] < 0.8), 0.8, 1)
    colours.append(np.stack([light ** 1.15, light ** 1.2, light, np.ones_like(light)], 1))
    for entry in hold:
        pairs = (list(entry.items()) + [("root", 0.0)] * 4)[:4]
        joints.append([NAMES.index(name) for name, _ in pairs])
        weights.append([weight for _, weight in pairs])
    indices.append(faces + start)


def place_uv(cell, u, v):
    i = list(CELLS).index(cell)
    margin = 0.06
    return ((i % COLUMNS + margin + (1 - 2 * margin) * u) * CELL / 128, (i // COLUMNS + margin + (1 - 2 * margin) * v) * CELL / 128)


def tube(rings, cell, up=(0, 1, 0), sides=SIDES, dark=1.0, arc=None):
    """Each ring is (middle, half width, half height, bones[, cell]). `arc` in radians leaves the bottom open."""
    middles = np.array([ring[0] for ring in rings], float)
    points, uv, hold, faces = [], [], [], []
    count = sides + 1
    for i, ring in enumerate(rings):
        way = middles[min(i + 1, len(rings) - 1)] - middles[max(i - 1, 0)]
        way /= np.linalg.norm(way)
        side = np.cross(up, way)
        side /= np.linalg.norm(side)
        over = np.cross(way, side)
        for k in range(count):
            angle = (k / sides - 0.5) * (arc or TAU)
            points.append(middles[i] + side * np.sin(angle) * ring[1] + over * np.cos(angle) * ring[2])
            uv.append(place_uv(ring[4] if len(ring) > 4 else cell, abs(k / sides - 0.5) * 2, i / (len(rings) - 1)))
            hold.append(ring[3])
    for i in range(len(rings) - 1):
        for k in range(sides):
            a, b = i * count + k, (i + 1) * count + k
            faces += [(a, b, a + 1), (a + 1, b, b + 1)]
    if arc is None:
        for i, flip in ((0, False), (len(rings) - 1, True)):
            middle = len(points)
            points.append(middles[i])
            uv.append(place_uv(rings[i][4] if len(rings[i]) > 4 else cell, 0.5, 0.0 if i == 0 else 1.0))
            hold.append(rings[i][3])
            for k in range(sides):
                a, b = i * count + k, i * count + k + 1
                faces.append((middle, b, a) if flip else (middle, a, b))
    # Outside is outside.
    p = np.array(points)
    corners = p[np.array(faces)]
    flat = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
    closest = middles[np.argmin(((corners.mean(1)[:, None] - middles[None]) ** 2).sum(2), 1)]
    if (flat * (corners.mean(1) - closest)).sum() < 0:
        faces = [face[::-1] for face in faces]
    add(points, faces, uv, hold, dark)


def ball(middle, size, cell, hold):
    rings = [(np.array(middle) + (np.sin(t) * size[0] * (1 if middle[0] > 0 else -1), 0, 0), max(np.cos(t), 0.05) * size[2],
              max(np.cos(t), 0.05) * size[1], hold) for t in np.linspace(-1.5, 1.5, 6)]
    tube(rings, cell, sides=8)


def body_ring(z, table):
    zs = [row[0] for row in table]
    return [np.interp(z, zs, [row[k] for row in table]) for k in (1, 2, 3)]


# z, height of the middle, half width, half height
BODY = [(-0.78, 1.0, 0.09, 0.1), (-0.72, 0.99, 0.2, 0.21), (-0.56, 0.96, 0.29, 0.28), (-0.34, 0.95, 0.3, 0.28), (0.0, 0.93, 0.3, 0.27),
        (0.3, 0.94, 0.3, 0.29), (0.5, 0.97, 0.27, 0.28), (0.64, 1.0, 0.19, 0.2), (0.7, 1.0, 0.09, 0.1)]


def make_shape():
    body = {"body": 1.0}
    tube([((0, y, z), w, h, body) for z, y, w, h in BODY], "coat", sides=12)

    tube([((0, 0.98, 0.42), 0.2, 0.27, body), ((0, 1.12, 0.53), 0.175, 0.235, {"body": 0.5, "neck": 0.5}),
          ((0, 1.27, 0.62), 0.145, 0.19, {"neck": 1.0}), ((0, 1.42, 0.7), 0.125, 0.16, {"neck": 0.5, "neck_top": 0.5}),
          ((0, 1.57, 0.76), 0.12, 0.145, {"neck_top": 1.0}), ((0, 1.7, 0.8), 0.1, 0.11, {"neck_top": 0.4, "head": 0.6})], "coat", up=(0, 0, -1))

    head = {"head": 1.0}
    tube([((0, 1.73, 0.68), 0.07, 0.08, head), ((0, 1.72, 0.75), 0.135, 0.15, head), ((0, 1.68, 0.88), 0.15, 0.165, head),
          ((0, 1.6, 1.02), 0.118, 0.13, head), ((0, 1.53, 1.14), 0.105, 0.108, head, "belly"), ((0, 1.48, 1.23), 0.108, 0.105, head, "mane"),
          ((0, 1.45, 1.29), 0.06, 0.06, head, "mane")], "coat")
    # The white on its nose.
    tube([((0, y + 0.012, z), w, h, head) for y, z, w, h in ((1.72, 0.79, 0.05, 0.155), (1.68, 0.88, 0.06, 0.168), (1.6, 1.02, 0.045, 0.133),
          (1.535, 1.13, 0.04, 0.112))], "white", sides=4, arc=1.9)
    for side in (1, -1):
        ball((side * 0.137, 1.7, 0.9), (0.022, 0.042, 0.03), "eye", head)
        ball((side * 0.152, 1.716, 0.912), (0.01, 0.012, 0.01), "white", head)
        ball((side * 0.07, 1.5, 1.27), (0.03, 0.02, 0.02), "eye", head)
        tube([((side * 0.085, 1.8, 0.74), 0.05, 0.035, head), ((side * 0.1, 1.88, 0.745), 0.045, 0.03, head),
              ((side * 0.105, 1.98, 0.77), 0.006, 0.006, head)], "coat", up=(0, 0, 1), sides=6)

    # The mane, a bit wavy.
    tube([((0, 1.17, 0.3), 0.03, 0.05, body), ((0, 1.31, 0.38), 0.05, 0.1, {"body": 0.4, "neck": 0.6}), ((0, 1.45, 0.49), 0.055, 0.1, {"neck": 1.0}),
          ((0, 1.6, 0.56), 0.06, 0.11, {"neck": 0.5, "neck_top": 0.5}), ((0, 1.75, 0.63), 0.06, 0.1, {"neck_top": 0.5, "head": 0.5}),
          ((0, 1.87, 0.72), 0.06, 0.07, head), ((0, 1.865, 0.82), 0.055, 0.05, head), ((0, 1.79, 0.93), 0.02, 0.02, head)],
         "mane", up=(0, 0, -1), sides=8)
    tail, end = {"tail": 1.0}, {"tail_end": 1.0}
    tube([((0, 1.13, -0.7), 0.04, 0.04, body), ((0, 1.1, -0.8), 0.06, 0.06, tail), ((0, 0.96, -0.88), 0.085, 0.08, {"tail": 0.6, "tail_end": 0.4}),
          ((0, 0.76, -0.92), 0.095, 0.09, end), ((0, 0.56, -0.93), 0.075, 0.07, end), ((0, 0.42, -0.95), 0.015, 0.015, end)],
         "mane", up=(0, 0, 1), sides=8)

    for leg, (x, z) in LEGS.items():
        front = "front" in leg
        upper, lower, hoof = ({f"{part}_{leg}": 1.0} for part in ("upper", "lower", "hoof"))
        wide = 0.125 if front else 0.145
        back = 0.0 if front else -0.05
        knee = {f"upper_{leg}": 0.5, f"lower_{leg}": 0.5}
        tube([((x * 0.9, 1.02, z), wide * 0.8, wide * 1.15, {"body": 0.8, f"upper_{leg}": 0.2}), ((x, 0.84, z), wide, wide * 1.35, {"body": 0.35, f"upper_{leg}": 0.65}),
              ((x, 0.64, z + back * 0.4), wide * 0.86, wide * 1.0, upper), ((x, 0.46, z + back), 0.092, 0.1, knee), ((x, 0.4, z + back), 0.088, 0.095, lower),
              ((x, 0.25, z + back * 0.6), 0.08, 0.083, lower, "sock"), ((x, 0.15, z), 0.085, 0.09, {f"lower_{leg}": 0.5, f"hoof_{leg}": 0.5}, "sock")],
             "coat", up=(0, 0, 1), sides=8)
        # Hair over the hoof, on two of them.
        tube([((x, 0.21, z - 0.002), 0.086, 0.09, lower), ((x, 0.12, z), 0.112, 0.118, hoof), ((x, 0.085, z), 0.1, 0.105, hoof)],
             "white" if leg in ("front.l", "back.r") else "mane", up=(0, 0, 1), sides=8)
        tube([((x, 0.1, z + 0.005), 0.095, 0.1, hoof), ((x, 0.0, z + 0.02), 0.115, 0.128, hoof)], "hoof", up=(0, 0, 1), sides=8)

    # The cloth and the saddle lie on the body.
    def over(z, extra):
        y, w, h = body_ring(z, BODY)
        return (0, y, z), w + extra, h + extra
    cloth = [(-0.4, 0.016), (-0.38, 0.026), (0.0, 0.026), (0.3, 0.026), (0.32, 0.016)]
    tube([(*over(z, extra), body, "gold" if extra < 0.02 else "cloth") for z, extra in cloth], "cloth", sides=14, arc=3.7)
    tube([(*over(z, extra), body) for z, extra in ((-0.29, 0.02), (-0.27, 0.12), (-0.2, 0.09), (-0.08, 0.055), (0.06, 0.055), (0.15, 0.1), (0.19, 0.12), (0.21, 0.02))],
         "leather", sides=12, arc=2.2)
    tube([(*over(z, 0.012), body) for z in (0.06, 0.13)], "leather", sides=16, arc=TAU - 0.01)

    # The bridle and the reins.
    tube([((0, 1.565, 1.08), 0.122, 0.13, head), ((0, 1.55, 1.11), 0.12, 0.126, head)], "leather", sides=12, arc=TAU - 0.01)
    tube([((0, 1.72, 0.765), 0.146, 0.162, head), ((0, 1.71, 0.795), 0.153, 0.168, head)], "leather", sides=12, arc=TAU - 0.01)
    for side in (1, -1):
        ball((side * 0.122, 1.545, 1.095), (0.012, 0.024, 0.024), "gold", head)
        tube([((side * 0.13, 1.54, 1.09), 0.008, 0.012, head), ((side * 0.2, 1.42, 0.8), 0.008, 0.012, {"neck_top": 1.0}),
              ((side * 0.21, 1.38, 0.58), 0.008, 0.012, {"neck": 1.0}), ((side * 0.12, 1.42, 0.36), 0.008, 0.012, {"neck": 0.3, "body": 0.7}),
              ((side * 0.0, 1.43, 0.28), 0.008, 0.012, body)], "leather", sides=4)


# --- Animations ---
def turn(x=0.0, y=0.0, z=0.0):
    """A quaternion from degrees, applied as Y, X, Z."""
    x, y, z = np.radians([x, y, z]) / 2
    qx, qy, qz = (np.array(q) for q in ((np.sin(x), 0, 0, np.cos(x)), (0, np.sin(y), 0, np.cos(y)), (0, 0, np.sin(z), np.cos(z))))

    def times(a, b):
        return np.array([*(a[3] * b[:3] + b[3] * a[:3] + np.cross(a[:3], b[:3])), a[3] * b[3] - a[:3] @ b[:3]])
    return times(times(qy, qx), qz)


def wave(t, phase=0.0, times=1):
    return np.sin(TAU * (t * times - phase))


def idle(t):
    pose = {"neck": turn(1.5 + 1.5 * wave(t)), "neck_top": turn(1.5 * wave(t, 0.1)), "head": turn(2 * wave(t, 0.2), 4 * wave(t, 0.3)),
            "tail": turn(2 * wave(t), 0, 7 * wave(t, 0, 2)), "tail_end": turn(0, 0, 10 * wave(t, 0.15, 2))}
    return pose, (0, 0.006 * wave(t, 0.25), 0)


def step(pose, leg, t, phase, reach, bend, lean=0.0):
    """One leg: it goes back on the ground and comes forward in the air, folded. t = phase is when it is the most forward."""
    angle = TAU * (t - phase)
    lift = max(-np.sin(angle), 0.0) ** 0.8
    # Forward is negative.
    pose[f"upper_{leg}"] = turn(-reach * np.cos(angle) - lift * bend * 0.35 + lean)
    pose[f"lower_{leg}"] = turn(lift * bend)
    pose[f"hoof_{leg}"] = turn(lift * bend * 0.7 + max(-np.cos(angle), 0) * 12)


def walk(t):
    pose = {}
    for leg, phase in (("back.l", 0.0), ("front.l", 0.25), ("back.r", 0.5), ("front.r", 0.75)):
        step(pose, leg, t, phase, 24, 46)
    pose |= {"body": turn(0, 0, 1.5 * wave(t)), "neck": turn(3 + 4 * wave(t, 0, 2)), "neck_top": turn(2 * wave(t, 0.1, 2)), "head": turn(-3 * wave(t, 0.05, 2)),
             "tail": turn(-6, 0, 8 * wave(t)), "tail_end": turn(0, 0, 10 * wave(t, 0.15))}
    return pose, (0, 0.018 * wave(t, 0.1, 2) - 0.02, 0)


def run(t):
    pose = {}
    for leg, phase in (("back.l", 0.0), ("back.r", 0.1), ("front.l", 0.42), ("front.r", 0.54)):
        step(pose, leg, t, phase, 44, 80)
    pitch = 6 * wave(t, 0.05)
    pose |= {"body": turn(pitch), "neck": turn(14 - pitch * 0.4 + 6 * wave(t, 0.3)), "neck_top": turn(8 + 4 * wave(t, 0.4)),
             "head": turn(-14 - 5 * wave(t, 0.35)), "tail": turn(48 + 8 * wave(t, 0.2)), "tail_end": turn(18 + 14 * wave(t, 0.4), 0, 6 * wave(t))}
    return pose, (0, 0.07 * wave(t, 0.5) + 0.03, 0)


def rear(t):
    """Up on its back legs: when it comes, and before it goes."""
    up = np.sin(np.pi * np.clip(t, 0, 1)) ** 0.7
    kick = wave(t, 0, 3) * up
    pose = {"root": turn(-30 * up), "neck": turn(12 * up), "head": turn(16 * up), "tail": turn(20 * up)}
    for leg, side in (("front.l", 1), ("front.r", -1)):
        pose |= {f"upper_{leg}": turn(-38 * up + 16 * side * kick), f"lower_{leg}": turn(72 * up + 18 * side * kick)}
    for leg in ("back.l", "back.r"):
        pose |= {f"upper_{leg}": turn(14 * up), f"lower_{leg}": turn(14 * up)}
    return pose, (0, -0.13 * up, 0)


ANIMATIONS = {"idle-loop": (idle, 4.0), "walk-loop": (walk, 1.0), "run-loop": (run, 0.5), "taunt": (rear, 1.2)}


def write():
    binary, views, accessors = b"", [], []

    def accessor(array, kind, component, limits=False):
        nonlocal binary
        data = array.tobytes()
        views.append({"buffer": 0, "byteOffset": len(binary), "byteLength": len(data)})
        binary += data + b"\0" * (-len(data) % 4)
        entry = {"bufferView": len(views) - 1, "componentType": component, "count": len(array), "type": kind}
        if limits:
            entry |= {"min": np.atleast_1d(array.min(0)).tolist(), "max": np.atleast_1d(array.max(0)).tolist()}
        accessors.append(entry)
        return len(accessors) - 1

    index = np.concatenate(indices).ravel()
    weight = np.array(weights)
    attributes = {
        "POSITION": accessor(np.concatenate(positions).astype("<f4"), "VEC3", 5126, True),
        "NORMAL": accessor(np.concatenate(normals).astype("<f4"), "VEC3", 5126),
        "TEXCOORD_0": accessor(np.concatenate(uvs).astype("<f4"), "VEC2", 5126),
        "COLOR_0": accessor(np.concatenate(colours).astype("<f4"), "VEC4", 5126),
        "JOINTS_0": accessor(np.array(joints, "<u2"), "VEC4", 5123),
        "WEIGHTS_0": accessor((weight / weight.sum(1, keepdims=True)).astype("<f4"), "VEC4", 5126),
    }
    mesh = {"name": "Horse", "primitives": [{"attributes": attributes, "indices": accessor(index.astype("<u4"), "SCALAR", 5125), "material": 0}]}
    nodes = []
    for name, (parent, place) in BONES.items():
        origin = np.array(BONES[parent][1] if parent else (0, 0, 0), float)
        node = {"name": name, "translation": (np.array(place, float) - origin).round(5).tolist()}
        children = [NAMES.index(child) for child, (of, _) in BONES.items() if of == name]
        nodes.append(node | ({"children": children} if children else {}))
    inverse = np.tile(np.eye(4), (len(BONES), 1, 1))
    for i, (_, place) in enumerate(BONES.values()):
        # By columns.
        inverse[i, 3, :3] = -np.array(place)
    skin = {"joints": list(range(len(BONES))), "inverseBindMatrices": accessor(inverse.astype("<f4").reshape(-1, 16), "MAT4", 5126), "skeleton": 0}
    nodes += [{"name": "Horse", "mesh": 0, "skin": 0}, {"name": "Rig", "children": [0, len(BONES)]}]

    animations = []
    for name, (pose_at, length) in ANIMATIONS.items():
        times = np.linspace(0, length, round(length * (FPS if length < 2 else 8)) + 1)
        poses = [pose_at(t / length) for t in times]
        when = accessor(times.astype("<f4"), "SCALAR", 5126, True)
        samplers, channels = [], []

        def track(bone, path, values, kind):
            samplers.append({"input": when, "output": accessor(np.array(values, "<f4"), kind, 5126), "interpolation": "LINEAR"})
            channels.append({"sampler": len(samplers) - 1, "target": {"node": NAMES.index(bone), "path": path}})
        # All of them, so nothing stays from the animation before.
        for bone in BONES:
            if bone != "saddle":
                track(bone, "rotation", [pose.get(bone, turn()) for pose, _ in poses], "VEC4")
        track("root", "translation", [place for _, place in poses], "VEC3")
        animations.append({"name": name, "samplers": samplers, "channels": channels})

    document = json.dumps({
        "asset": {"version": "2.0", "generator": "make_horse.py"}, "scene": 0, "scenes": [{"nodes": [len(nodes) - 1]}], "nodes": nodes,
        "meshes": [mesh], "skins": [skin], "materials": [{"name": "horse"}], "animations": animations,
        "accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(binary)}],
    }, separators=(",", ":")).encode()
    document += b" " * (-len(document) % 4)
    with open(OUT / "horse.glb", "wb") as file:
        file.write(struct.pack("<4sII", b"glTF", 2, 28 + len(document) + len(binary)))
        file.write(struct.pack("<I4s", len(document), b"JSON") + document)
        file.write(struct.pack("<I4s", len(binary), b"BIN\0") + binary)
    print(f"{len(index) // 3} triangles, {(len(document) + len(binary)) // 1024} KB")


if __name__ == "__main__":
    (OUT / "textures").mkdir(exist_ok=True)
    make_texture()
    make_shape()
    write()
