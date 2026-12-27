#!/usr/bin/env python3
"""Makes room.glb and the textures of the look test. Needs numpy and Pillow.

    python3 make_room.py

Everything is original and made here. The mesh is split into small quads because the lighting is per
vertex, and the vertex colours hold baked ambient occlusion. demo/world/source/make_world.py uses the same tools.
"""
import json
import struct
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parent.parent
textures_path = OUT / "textures"
rng = np.random.default_rng(7)

# --- Textures -------------------------------------------------------------------------------------


def noise(size, cells, seed):
    """Smooth noise from 0 to 1 that tiles."""
    grid = np.random.default_rng(seed).random((cells, cells))
    t = np.arange(size) * cells / size
    i = t.astype(int)
    f = t - i
    f = f * f * (3 - 2 * f)
    a, b = i % cells, (i + 1) % cells
    fy, fx = f[:, None], f[None, :]
    top = grid[np.ix_(a, a)] * (1 - fx) + grid[np.ix_(a, b)] * fx
    low = grid[np.ix_(b, a)] * (1 - fx) + grid[np.ix_(b, b)] * fx
    return top * (1 - fy) + low * fy


def clouds(size, seed):
    return sum(noise(size, 4 * 2**o, seed + o) / 2 ** (o + 1) for o in range(5)) / (1 - 2**-5)


def blocks(size, rows, columns, offset, seed, joint=4.0, bevel=7.0):
    """Returns the distance to the joint (0 to 1), the light on the bevels and a value per block."""
    y, x = np.mgrid[0:size, 0:size].astype(float)
    wobble = (noise(size, 16, seed) - 0.5) * 5
    y2, x2 = (y + wobble) % size, x + (noise(size, 16, seed + 1) - 0.5) * 5
    height = size / rows
    row = (y2 // height).astype(int) % rows
    width = size / columns
    x2 = (x2 + (row % 2) * width * offset) % size
    column = (x2 // width).astype(int) % columns
    left, top = x2 % width, y2 % height
    edge = np.minimum(np.minimum(left, width - left), np.minimum(top, height - top))
    face = np.clip((edge - joint / 2) / 3.0, 0, 1)
    light = np.clip(1 - (top - joint / 2) / bevel, 0, 1) - np.clip(1 - (height - top - joint / 2) / bevel, 0, 1)
    values = np.random.default_rng(seed + 2).random((rows, columns))
    return face, light * face, values[row, column]


def paint(name, value, dark, light, extra=None):
    value = np.clip(value, 0, 1)[..., None]
    colour = np.array(dark) * (1 - value) + np.array(light) * value
    if extra is not None:
        amount, tint = extra
        colour = colour * (1 - amount[..., None]) + np.array(tint) * amount[..., None]
    image = Image.fromarray(np.clip(colour, 0, 255).astype(np.uint8))
    # A palette of 256 colours, like many PS2 textures.
    image.quantize(256, dither=Image.Dither.FLOYDSTEINBERG).convert("RGB").save(textures_path / name, optimize=True)


def make_textures():
    (OUT / "textures").mkdir(exist_ok=True)
    s = 256
    grain = clouds(s, 11)

    face, light, value = blocks(s, 6, 3, 0.5, 21)
    moss = np.clip((clouds(s, 40) - 0.56) * 5, 0, 1) * 0.55
    paint("wall.png", face * (0.42 + 0.25 * value + 0.45 * (grain - 0.5) + 0.22 * light) + 0.06,
          (44, 40, 48), (196, 184, 168), (moss, (74, 92, 54)))

    face, light, value = blocks(s, 3, 3, 0.35, 31, joint=6, bevel=6)
    crack = np.clip(1 - np.abs(clouds(s, 55) - 0.5) * 60, 0, 1) * 0.35
    dirt = np.clip((clouds(s, 60) - 0.52) * 4, 0, 1) * 0.5
    paint("floor.png", face * (0.5 + 0.2 * value + 0.4 * (grain - 0.5) + 0.12 * light - crack) + 0.1,
          (46, 42, 44), (178, 170, 156), (dirt, (92, 84, 56)))

    paint("trim.png", 0.55 + 0.6 * (clouds(s, 71) - 0.5) + 0.12 * (noise(s, 64, 73) - 0.5),
          (78, 72, 78), (206, 194, 176))

    y, x = np.mgrid[0:s, 0:s].astype(float)
    plank = (x // 64).astype(int)
    edge = np.minimum(x % 64, 64 - x % 64)
    lines = np.sin((x + 9 * noise(s, 4, 81) * 4) * 2 * np.pi / 16 + plank * 2.1) * 0.5 + 0.5
    paint("wood.png", np.clip((edge - 1) / 3, 0, 1) * (0.35 + 0.3 * lines * noise(s, 8, 82) + 0.35 * noise(s, 32, 83)
          + 0.12 * (plank % 2)), (38, 24, 18), (172, 120, 74))

    # A banner: a gold border and a star on red cloth.
    h, w = 256, 128
    y, x = np.mgrid[0:h, 0:w].astype(float)
    folds = 0.75 + 0.25 * np.sin(x / w * np.pi * 5)
    cloth = np.array([132, 28, 40]) * folds[..., None]
    border = np.minimum(np.minimum(x, w - 1 - x), np.minimum(y, h - 1 - y))
    dx, dy = np.abs(x - w / 2 + 0.5), np.abs(y - 100)
    star = (np.sqrt(dx) + np.sqrt(dy)) < 6.6
    gold = ((border > 6) & (border < 12)) | star
    cloth[gold] = np.array([214, 168, 84]) * folds[gold][:, None]
    Image.fromarray(np.clip(cloth, 0, 255).astype(np.uint8)).save(OUT / "textures/banner.png", optimize=True)

    # Grass blades. The colour continues outside the blades, so the filtered edges have no dark outline.
    s = 128
    y, x = np.mgrid[0:s, 0:s].astype(float)
    up = 1 - y / (s - 1)
    alpha = np.zeros((s, s))
    shade = np.full((s, s), 0.45)
    for _ in range(26):
        root, lean, tall = rng.uniform(18, 110), rng.uniform(-34, 34), rng.uniform(0.45, 0.97)
        t = up / tall
        inside = (np.abs(x - root - lean * t * t) < 4.2 * (1 - t) + 0.4) & (t <= 1)
        alpha[inside] = 1
        shade[inside] = rng.uniform(0.35, 0.75)
    value = np.clip(shade * (0.45 + 0.75 * up), 0, 1)[..., None]
    colour = np.array([22, 40, 22]) * (1 - value) + np.array([148, 176, 84]) * value
    Image.fromarray(np.dstack([colour, alpha * 255]).astype(np.uint8)).save(OUT / "textures/grass.png", optimize=True)

    # A soft dot for flames, sparks and the shadow under characters.
    s = 64
    y, x = np.mgrid[0:s, 0:s] - (s - 1) / 2
    dot = np.clip(1 - np.hypot(x, y) / (s / 2 - 1), 0, 1) ** 1.5
    white = np.full((s, s, 3), 255.0)
    Image.fromarray(np.dstack([white, dot * 255]).astype(np.uint8)).save(OUT.parent.parent / "assets/sprites/vfx/soft_dot.png", optimize=True)

    # What shiny materials reflect: a night sky, a warm horizon and one highlight.
    s = 128
    y, x = (np.mgrid[0:s, 0:s] - (s - 1) / 2) / (s / 2)
    sky = np.clip(-y, 0, 1)[..., None] * np.array([70, 104, 160])
    ground = np.clip(1 - np.abs(y - 0.25) * 3, 0, 1)[..., None] * np.array([96, 62, 34])
    glint = np.clip(1 - np.hypot(x + 0.35, y + 0.45) * 3.2, 0, 1)[..., None] ** 2 * 255
    Image.fromarray(np.clip(sky + ground + glint, 0, 255).astype(np.uint8)).save(OUT / "textures/shine.png", optimize=True)


# --- Room -----------------------------------------------------------------------------------------

parts = {}  # name -> list of (positions, normals, uvs, indices)
occluders = []  # boxes that darken what is near them: (min, max)
solids = []  # boxes to collide with: (min, max)


def add(name, positions, normals, uvs, indices, alpha=None):
    """`alpha` is the alpha of the vertex colour, which blends two textures in some materials."""
    alpha = np.ones(len(positions)) if alpha is None else np.asarray(alpha, float)
    parts.setdefault(name, []).append([np.asarray(a, float) for a in (positions, normals, uvs)] + [np.asarray(indices), alpha])


def clear():
    parts.clear()
    occluders.clear()
    solids.clear()


def quad(name, origin, u, v, size, scale, uvs=None):
    """A quad split into cells of about `size` metres. `u` x `v` points outwards."""
    origin, u, v = (np.asarray(a, float) for a in (origin, u, v))
    nu = max(1, round(np.linalg.norm(u) / size))
    nv = max(1, round(np.linalg.norm(v) / size))
    normal = np.cross(u, v)
    normal /= np.linalg.norm(normal)
    a, b = np.meshgrid(np.linspace(0, 1, nu + 1), np.linspace(0, 1, nv + 1))
    a, b = a.ravel()[:, None], b.ravel()[:, None]
    positions = origin + u * a + v * b
    if uvs is not None:
        uv = np.hstack([a, 1 - b])
    elif abs(normal[1]) > 0.5:
        uv = positions[:, [0, 2]] / scale
    else:
        uv = np.stack([positions[:, 2] if abs(normal[0]) > 0.5 else positions[:, 0], -positions[:, 1]], 1) / scale
    i = np.arange(nv)[:, None] * (nu + 1) + np.arange(nu)[None, :]
    i = i.ravel()
    # glTF front faces are counter-clockwise.
    indices = np.stack([i, i + 1, i + nu + 2, i, i + nu + 2, i + nu + 1], 1).ravel()
    add(name, positions, np.tile(normal, (len(positions), 1)), uv, indices)


def box(name, low, high, scale=2.0, size=0.6, faces="NSEWUD", solid=True):
    low, high = np.asarray(low, float), np.asarray(high, float)
    x, y, z = high - low
    X, Y, Z = np.diag([x, y, z])
    sides = {
        "S": (low + Z, X, Y), "N": (low + X, -X, Y), "E": (low + X + Z, -Z, Y), "W": (low, Z, Y),
        "U": (low + Y + Z, X, -Z), "D": (low, X, Z),
    }
    for face in faces:
        quad(name, *sides[face], size, scale)
    occluders.append((low, high))
    if solid:
        solids.append((low, high))


def pillar(x, z, height, radius=0.45, broken=False):
    base = 0.0
    box("Trim", (x - 0.65, base, z - 0.65), (x + 0.65, base + 0.3, z + 0.65), size=0.45, faces="NSEWU", solid=False)
    n, rows = 12, max(2, round(height / 0.6))
    angle = np.linspace(0, 2 * np.pi, n + 1)
    ring = np.stack([np.sin(angle), np.zeros(n + 1), np.cos(angle)], 1)
    t = np.linspace(0, 1, rows + 1)
    positions = np.concatenate([np.array([x, 0.3 + k * (height - 0.3), z]) + ring * radius * (1 - 0.12 * k) for k in t])
    if broken:
        top = slice(-(n + 1), None)
        jag = 0.35 * np.sin(angle * 2) + 0.2 * np.sin(angle * 5)
        positions[top, 1] += jag - 0.2
        rim = positions[top].copy()
        middle = np.array([[x, rim[:, 1].mean() - 0.1, z]])
        cap = np.concatenate([middle, rim])
        add("Trim", cap, np.tile([0, 1.0, 0], (n + 2, 1)), cap[:, [0, 2]] / 2,
            np.array([[0, i + 1, i + 2] for i in range(n)]).ravel())
    uv = np.stack([np.tile(np.linspace(0, 2, n + 1), rows + 1), -positions[:, 1] / 2], 1)
    i = (np.arange(rows)[:, None] * (n + 1) + np.arange(n)[None, :]).ravel()
    add("Trim", positions, np.tile(ring, (rows + 1, 1)), uv,
        np.stack([i, i + 1, i + n + 2, i, i + n + 2, i + n + 1], 1).ravel())
    if not broken:
        box("Trim", (x - 0.6, height, z - 0.6), (x + 0.6, height + 0.35, z + 0.6), size=0.45, solid=False)
    r = radius * 0.75
    occluders.append((np.array([x - r, 0, z - r]), np.array([x + r, height - 0.3, z + r])))
    solids.append((np.array([x - 0.6, 0, z - 0.6]), np.array([x + 0.6, height, z + 0.6])))


def grass(x, z, size):
    """Two crossed quads. The normals point up, so the light matches the floor."""
    turn = rng.uniform(0, np.pi)
    for k in (0, np.pi / 2):
        d = np.array([np.cos(turn + k), 0, np.sin(turn + k)]) * size / 2
        base = np.array([x, 0, z])
        up = np.array([0, size * 0.8, 0])
        positions = [base - d, base + d, base + d + up, base - d + up]
        add("Grass", positions, np.tile([0, 1.0, 0], (4, 1)), [[0, 1], [1, 1], [1, 0], [0, 0]], [0, 1, 2, 0, 2, 3])


def make_room():
    quad("Floor", (-8, 0, 6), (16, 0, 0), (0, 0, -12), 0.5, 3.0)
    solids.append((np.array([-9, -0.5, -7]), np.array([9, 0, 7])))

    # Walls. The tops are uneven because the place is a ruin.
    def wall(axis, at, steps):
        for start, end, height in steps:
            if axis == "x":
                low, high = (start, 0, at), (end, height, at + 0.7)
            else:
                low, high = (at, 0, start), (at + 0.7, height, end)
            box("Walls", low, high, scale=3.0, faces="NSEWU")
    wall("x", -6.7, [(-8.7, -5, 4.2), (-5, -1.4, 5.2), (1.4, 5, 5.2), (5, 8.7, 3.4)])
    wall("x", 6.0, [(-8.7, -3, 3.8), (-3, 3, 3.4), (3, 8.7, 3.0)])
    wall("z", -8.7, [(-6, -1, 4.2), (-1, 2, 3.1), (2, 6, 3.4)])
    wall("z", 8.0, [(-6, -3, 3.4), (-3, 1, 4.4), (1, 6, 3.0)])
    # The gate behind the crystal: a lintel, a closed door and its doorstep.
    box("Trim", (-1.7, 3.6, -6.8), (1.7, 4.2, -5.9), size=0.45)
    box("Trim", (-1.7, 0, -6.8), (-1.3, 3.6, -5.9), size=0.45)
    box("Trim", (1.3, 0, -6.8), (1.7, 3.6, -5.9), size=0.45)
    box("Walls", (-1.4, 4.2, -6.7), (1.4, 5.6, -6.0), scale=3.0)
    box("Wood", (-1.4, 0, -6.7), (1.4, 3.6, -6.35), scale=1.4, faces="S")
    box("Trim", (-1.3, 0, -6.35), (1.3, 0.6, -5.8), size=0.45, faces="U")
    # Skirting along the walls.
    for low, high in [((-8, 0, -6), (-1.7, 0.35, -5.8)), ((1.7, 0, -6), (8, 0.35, -5.8)),
                      ((-8, 0, -5.8), (-7.8, 0.35, 6)), ((7.8, 0, -5.8), (8, 0.35, 6))]:
        box("Trim", low, high, size=0.45, faces="NSEWU", solid=False)

    # The dais, three steps and a ramp to walk on.
    box("Trim", (-3, 0, -5.8), (3, 0.6, -2.8), size=0.45, faces="NSEWU")
    for i in range(3):
        box("Trim", (-1.8, 0, -2.8 + i * 0.35), (1.8, 0.45 - i * 0.15, -2.45 + i * 0.35), size=0.4, faces="SEWU", solid=False)
    box("Trim", (-0.6, 0.6, -4.8), (0.6, 0.85, -3.6), size=0.3, faces="NSEWU")

    for x, z, height, broken in [(-4.6, -1.4, 3.9, False), (4.6, -1.4, 3.9, False), (-4.6, 2.8, 3.9, False), (4.6, 2.8, 1.7, True)]:
        pillar(x, z, height, broken=broken)
    # What is left of the broken pillar, and crates.
    box("Trim", (5.7, 0, 3.6), (6.5, 0.5, 4.2), size=0.3, faces="NSEWU")
    box("Trim", (5.2, 0, 4.4), (5.6, 0.3, 4.8), size=0.3, faces="NSEWU")
    for low, high in [((-7.5, 0, 3.6), (-6.4, 1.1, 4.7)), ((-6.2, 0, 4.4), (-5.3, 0.9, 5.3)), ((-7.4, 1.1, 3.8), (-6.6, 1.9, 4.6))]:
        box("Wood", low, high, scale=1.1, size=0.4, faces="NSEWU")
    # Torch holders on the front of the pillars.
    for x, z in [(-4.6, -0.75), (4.6, -0.75)]:
        box("Wood", (x - 0.06, 1.6, z - 0.2), (x + 0.06, 1.72, z + 0.16), size=0.4, solid=False)
        box("Wood", (x - 0.09, 1.66, z + 0.08), (x + 0.09, 2.05, z + 0.26), size=0.4, solid=False)
    for x in (-3.4, 3.4):
        quad("Banner", (x - 0.6, 1.5, -5.96), (1.2, 0, 0), (0, 2.4, 0), 0.4, 1, uvs=True)

    # Towers outside, to give the fog something to fade.
    for x, z, w, h in [(-13, -22, 5, 15), (9, -30, 6, 21), (22, -14, 6, 13), (-26, -6, 7, 16), (2, -44, 10, 27)]:
        box("Walls", (x - w / 2, 0, z - w / 2), (x + w / 2, h, z + w / 2), scale=5.0, size=2.5, faces="NSEWU", solid=False)
        box("Walls", (x - w / 2 - 0.5, h, z - w / 2 - 0.5), (x + w / 2 + 0.5, h + 1.4, z + w / 2 + 0.5), scale=5.0, size=2.5, solid=False)

    count = 0
    while count < 90:
        x, z = rng.uniform(-7.7, 7.7), rng.uniform(-5.6, 5.7)
        near_wall = min(8 - abs(x), 6 - abs(z)) < 1.3
        blocked = any(l[0] - 0.1 < x < h[0] + 0.1 and l[2] - 0.1 < z < h[2] + 0.1 and h[1] > 0.1 for l, h in occluders)
        if not blocked and (near_wall or rng.random() < 0.06):
            grass(x, z, rng.uniform(0.45, 0.85))
            count += 1


def occlusion(positions, normals):
    """How open each vertex is, from 0 to 1, from rays against the boxes."""
    low = np.array([o[0] for o in occluders])
    high = np.array([o[1] for o in occluders])
    n = 96
    i = np.arange(n) + 0.5
    phi, up = np.pi * (1 + 5**0.5) * i, 1 - 2 * i / n
    sphere = np.stack([np.cos(phi) * np.sqrt(1 - up**2), up, np.sin(phi) * np.sqrt(1 - up**2)], 1)
    result = np.ones(len(positions))
    reach = 3.0
    for k, (p, normal) in enumerate(zip(positions, normals)):
        rays = sphere + normal * 1.001  # cosine weighted
        rays /= np.linalg.norm(rays, axis=1)[:, None]
        start = p + normal * 0.03
        with np.errstate(divide="ignore", invalid="ignore"):
            a = (low[None] - start) / rays[:, None]
            b = (high[None] - start) / rays[:, None]
        near = np.nanmax(np.minimum(a, b), 2)
        far = np.nanmin(np.maximum(a, b), 2)
        hit = (far > np.maximum(near, 0)) & (near > -1e-6) & (near < reach)
        distance = np.where(hit, np.maximum(near, 0), reach).min(1)
        # The floor blocks the rays that go down.
        with np.errstate(divide="ignore"):
            floor = np.where(rays[:, 1] < 0, -start[1] / rays[:, 1], reach)
        distance = np.minimum(distance, np.clip(floor, 0, reach))
        result[k] = max((distance / reach).mean(), 0) ** 0.5
    return result


# The ramp over the steps of the room.
STEPS = ([[-1.8, 0, -1.6], [1.8, 0, -1.6], [1.8, 0.6, -2.8], [-1.8, 0.6, -2.8], [-1.8, 0, -2.8], [1.8, 0, -2.8]],
         [0, 1, 2, 0, 2, 3, 0, 3, 4, 1, 5, 2])


def write_glb(path=OUT / "room.glb", surfaces=(STEPS,)):
    """`surfaces` are more shapes to collide with: lists of positions and indices."""
    binary, views, accessors, meshes, nodes, materials = b"", [], [], [], [], []

    def accessor(array, kind, component, target, limits=False):
        nonlocal binary
        data = array.tobytes()
        views.append({"buffer": 0, "byteOffset": len(binary), "byteLength": len(data), "target": target})
        binary += data + b"\0" * (-len(data) % 4)
        entry = {"bufferView": len(views) - 1, "componentType": component, "count": len(array), "type": kind}
        if limits:
            entry |= {"min": array.min(0).tolist(), "max": array.max(0).tolist()}
        accessors.append(entry)
        return len(accessors) - 1

    triangles = 0
    for name, pieces in parts.items():
        offset, index = 0, []
        for piece in pieces:
            index.append(piece[3] + offset)
            offset += len(piece[0])
        positions, normals, uvs = (np.concatenate([p[k] for p in pieces]) for k in range(3))
        index = np.concatenate(index)
        open_ = occlusion(positions, normals)
        if name == "Grass":
            open_ = open_ * np.where(positions[:, 1] < 0.01, 0.55, 1.0)
        # Dark corners lean to blue.
        colour = np.stack([open_ ** 1.5, open_ ** 1.4, open_ ** 1.15, np.concatenate([p[4] for p in pieces])], 1)
        primitive = {
            "attributes": {
                "POSITION": accessor(positions.astype("<f4"), "VEC3", 5126, 34962, True),
                "NORMAL": accessor(normals.astype("<f4"), "VEC3", 5126, 34962),
                "TEXCOORD_0": accessor(uvs.astype("<f4"), "VEC2", 5126, 34962),
                "COLOR_0": accessor(colour.astype("<f4"), "VEC4", 5126, 34962),
            },
            "indices": accessor(index.astype("<u4"), "SCALAR", 5125, 34963),
            "material": len(materials),
        }
        materials.append({"name": name.lower()})
        meshes.append({"name": name, "primitives": [primitive]})
        nodes.append({"name": name, "mesh": len(meshes) - 1})
        triangles += len(index) // 3
        print(f"{name}: {len(index) // 3} triangles")

    # Simple boxes to collide with, plus a ramp over the steps.
    positions, index = [], []
    order = [0, 2, 1, 1, 2, 3, 4, 5, 6, 5, 7, 6, 0, 1, 4, 1, 5, 4, 2, 6, 3, 3, 6, 7, 0, 4, 2, 2, 4, 6, 1, 3, 5, 3, 7, 5]
    for low, high in solids:
        corners = [[(low, high)[(k >> a) & 1][a] for a in range(3)] for k in range(8)]
        index += [i + len(positions) for i in order]
        positions += corners
    for more_positions, more_index in surfaces:
        index += [int(i) + len(positions) for i in more_index]
        positions += [list(map(float, p)) for p in more_positions]
    if index:
        meshes.append({"name": "Collision", "primitives": [{
            "attributes": {"POSITION": accessor(np.array(positions, "<f4"), "VEC3", 5126, 34962, True)},
            "indices": accessor(np.array(index, "<u4"), "SCALAR", 5125, 34963)}]})
        nodes.append({"name": "Collision-colonly", "mesh": len(meshes) - 1})

    document = json.dumps({
        "asset": {"version": "2.0", "generator": "make_room.py"}, "scene": 0,
        "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": meshes, "materials": materials,
        "accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(binary)}],
    }).encode()
    document += b" " * (-len(document) % 4)
    with open(path, "wb") as file:
        file.write(struct.pack("<4sII", b"glTF", 2, 28 + len(document) + len(binary)))
        file.write(struct.pack("<I4s", len(document), b"JSON") + document)
        file.write(struct.pack("<I4s", len(binary), b"BIN\0") + binary)
    print("Total:", triangles, "triangles")


if __name__ == "__main__":
    make_textures()
    make_room()
    write_glb()
