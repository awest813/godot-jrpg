#!/usr/bin/env python3
"""Makes the meshes and textures of the demo game: the town, the old road, the ruins, the battle
stages, the camp and the statue.

    python3 make_world.py

Everything is original. The tools come from the look test. Needs numpy and Pillow.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(OUT.parent / "look_test/source"))
import make_room as kit  # noqa: E402

rng = np.random.default_rng(3)
UP = np.array([0.0, 1, 0])


# --- Textures -------------------------------------------------------------------------------------


def make_textures():
    s = 256
    kit.textures_path = OUT / "textures"
    grain = kit.clouds(s, 101)
    blades = kit.noise(s, 64, 103) * 0.6 + kit.noise(s, 32, 104) * 0.4
    kit.paint("meadow.png", 0.2 + 0.45 * grain + 0.35 * blades, (38, 62, 28), (138, 164, 74))
    pebbles = np.clip((kit.noise(s, 32, 111) - 0.68) * 5, 0, 1)
    kit.paint("path.png", 0.25 + 0.6 * kit.clouds(s, 112), (88, 66, 44), (190, 156, 112), (pebbles * 0.6, (176, 168, 152)))

    # Roof tiles: rows that overlap.
    y, x = np.mgrid[0:s, 0:s].astype(float)
    row = (y // 32).astype(int)
    x2 = (x + row % 2 * 16) % s
    tile = np.random.default_rng(5).random((8, 8))[row % 8, (x2 // 32).astype(int)]
    edge = np.minimum(x2 % 32, 32 - x2 % 32)
    kit.paint("roof.png", (0.3 + 0.5 * (y % 32) / 32) * np.clip(edge / 3, 0.35, 1) + 0.25 * (tile - 0.5) + 0.25 * (grain - 0.5),
              (62, 24, 26), (196, 92, 66))

    # Plaster between beams. The picture covers one floor of a house.
    beam = np.minimum.reduce([y, s - 1 - y, np.abs(x - 0), np.abs(x - s), np.abs(x - 128)])
    brace = np.abs((x % 128) - (y * 0.5)) < 7
    plaster = np.clip(0.55 + 0.6 * (kit.clouds(s, 121) - 0.5), 0, 1)[..., None]
    colour = np.array([150, 132, 104]) * (1 - plaster) + np.array([236, 220, 186]) * plaster
    wood = np.clip(0.4 + 0.8 * (kit.noise(s, 32, 122) - 0.5), 0, 1)[..., None]
    timber = np.array([52, 34, 24]) * (1 - wood) + np.array([116, 80, 52]) * wood
    colour = np.where(((beam < 11) | brace)[..., None], timber, colour)
    Image.fromarray(colour.astype(np.uint8)).quantize(256).convert("RGB").save(OUT / "textures/house.png", optimize=True)

    # A window, a door and its frame, side by side.
    h, w = 128, 128
    y, x = np.mgrid[0:h, 0:w].astype(float)
    picture = np.zeros((h, w, 3)) + np.array([84, 56, 38])
    u = x % 64
    glass = (x < 64) & (u > 8) & (u < 56) & (y > 10) & (y < 118) & (np.abs(u - 32) > 3) & (np.abs(y - 64) > 3)
    picture[glass] = (np.array([255, 214, 128]) * (0.65 + 0.35 * (1 - y / h))[..., None])[glass]
    door = (x >= 64) & (u > 7) & (u < 57) & (y > 8)
    picture[door] = (np.array([122, 74, 44]) * (0.75 + 0.25 * np.cos(u / 10 * 2 * np.pi))[..., None])[door]
    picture[(x >= 64) & (np.hypot(u - 48, y - 70) < 4)] = (232, 190, 96)
    Image.fromarray(np.clip(picture, 0, 255).astype(np.uint8)).save(OUT / "textures/openings.png", optimize=True)

    y, x = np.mgrid[0:s, 0:s].astype(float)
    ridge = np.sin((x + 20 * kit.noise(s, 4, 131)) * 2 * np.pi / 32) * 0.5 + 0.5
    kit.paint("bark.png", 0.15 + 0.55 * ridge * kit.noise(s, 16, 132) + 0.4 * (grain - 0.3), (44, 30, 24), (142, 108, 80))

    # A clump of leaves with a ragged edge.
    s = 128
    y, x = np.mgrid[0:s, 0:s].astype(float)
    alpha, shade = np.zeros((s, s)), np.full((s, s), 0.4)
    leaves = np.random.default_rng(9)
    for _ in range(420):
        angle, far = leaves.uniform(0, 2 * np.pi), np.sqrt(leaves.random()) * 50
        cx, cy, turn = 64 + np.cos(angle) * far, 64 + np.sin(angle) * far, leaves.uniform(0, np.pi)
        a = (x - cx) * np.cos(turn) + (y - cy) * np.sin(turn)
        b = -(x - cx) * np.sin(turn) + (y - cy) * np.cos(turn)
        inside = (a / 9) ** 2 + (b / 4.5) ** 2 < 1
        alpha[inside] = 1
        shade[inside] = leaves.uniform(0.25, 0.7) + 0.3 * (1 - cy / s)
    value = np.clip(shade, 0, 1)[..., None]
    colour = np.array([24, 46, 28]) * (1 - value) + np.array([132, 172, 72]) * value
    Image.fromarray(np.dstack([colour, alpha * 255]).astype(np.uint8)).save(OUT / "textures/leaves.png", optimize=True)


def make_ground_textures():
    """What a Ground3D is painted with, besides the meadow and the path."""
    s = 256
    kit.textures_path = OUT / "textures"
    y, x = np.mgrid[0:s, 0:s].astype(float)

    def cells(rows, columns, seed, stretch=1.0, y=y, x=x):
        """Stones that go on at the other side of the picture: how far the joint is, and which stone it is."""
        stones = np.random.default_rng(seed)
        places = np.stack(np.meshgrid(np.arange(rows), np.arange(columns), indexing="ij"), -1) + stones.uniform(0.18, 0.82, (rows, columns, 2))
        middle = (places * (s / rows, s / columns)).reshape(-1, 2)
        way = np.abs(np.stack([y[..., None] - middle[:, 0], x[..., None] - middle[:, 1]]))
        way = np.minimum(way, s - way)
        far = np.hypot(way[0] * stretch, way[1])
        order = np.argsort(far, axis=-1)
        near = np.take_along_axis(far, order[..., :2], -1)
        return near[..., 1] - near[..., 0], order[..., 0], stones.uniform(-1, 1, rows * columns)

    joint, stone, shades = cells(9, 9, 21)
    joint = np.clip(joint / 9, 0, 1)
    shades = shades[stone] * 0.16
    kit.paint("cobbles.png", joint * (0.62 + shades + 0.3 * (kit.noise(s, 32, 141) - 0.5)) + 0.08, (58, 54, 52), (178, 170, 156))
    # The light on the water: bright lines between dark cells.
    joint, _, _ = cells(6, 6, 24, 1.0, (y + 10 * kit.noise(s, 8, 191)) % s, (x + 10 * kit.noise(s, 8, 192)) % s)
    kit.paint("ripples.png", (1 - np.clip(joint / 20, 0, 1)) ** 1.6, (0, 0, 0), (255, 255, 255))
    ripples = np.sin((y + 22 * kit.noise(s, 4, 151)) * 2 * np.pi / 21.333) * 0.5 + 0.5
    kit.paint("sand.png", 0.35 + 0.25 * ripples + 0.4 * (kit.clouds(s, 152) - 0.2), (164, 128, 84), (236, 208, 152))
    kit.paint("snow.png", 0.35 + 0.8 * (kit.clouds(s, 161) - 0.2), (124, 142, 176), (196, 206, 220))
    kit.paint("dry_grass.png", 0.2 + 0.45 * kit.clouds(s, 171) + 0.35 * kit.noise(s, 64, 172), (92, 78, 40), (188, 166, 92))
    wobble = kit.noise(s, 32, 182)
    # Broken layers with ragged borders, and not the stones of a wall.
    joint, stone, shades = cells(13, 3, 23, 3.0, (y + 26 * kit.clouds(s, 184) + 8 * wobble) % s, (x + 34 * kit.clouds(s, 185)) % s)
    kit.paint("cliff.png", (0.5 + 0.17 * shades[stone] + 0.5 * (kit.clouds(s, 183) - 0.4) + 0.25 * (wobble - 0.5)) * (0.72 + 0.28 * np.clip(joint / 9, 0, 1)),
              (62, 54, 50), (178, 160, 138))


# --- Pieces ---------------------------------------------------------------------------------------


def solid(x, z, w, d, h=4.0, y=-1.0):
    kit.solids.append((np.array([x - w / 2, y, z - d / 2]), np.array([x + w / 2, h, z + d / 2])))


def distance_to_path(points, path):
    """How far each point (x, z) is from a line made of points."""
    path = np.asarray(path, float)
    best = np.full(len(points), np.inf)
    for a, b in zip(path[:-1], path[1:]):
        along = b - a
        t = np.clip(((points - a) @ along) / max(along @ along, 1e-9), 0, 1)
        best = np.minimum(best, np.linalg.norm(points - (a + t[:, None] * along), axis=1))
    return best


class Ground:
    """A field of small quads with hills and paths. Paths are flat, and the hills start at `flat` metres."""

    def __init__(self, low, high, paths, width=1.6, flat=5.0, hills=2.5, seed=1, cell=1.0):
        self.low, self.high, self.paths, self.width = low, high, paths, width
        self.flat, self.hills, self.cell = flat, hills, cell
        self.grid = kit.clouds(256, seed)

    def near(self, points):
        return np.minimum.reduce([distance_to_path(points, path) for path in self.paths])

    def bump(self, points, size):
        i = (points / size * 256).astype(int) % 256
        return self.grid[i[:, 1], i[:, 0]]

    def height(self, points):
        points = np.atleast_2d(np.asarray(points, float))
        rise = np.clip((self.near(points) - self.flat) / 8.0, 0, 1)
        return rise * rise * (3 - 2 * rise) * self.hills * (0.35 + 1.1 * self.smooth(points))

    def smooth(self, points):
        return 0.5 + 0.25 * np.sin(points[:, 0] * 0.21 + 1.7) + 0.25 * np.sin(points[:, 1] * 0.17 + points[:, 0] * 0.08)

    def build(self):
        xs = np.arange(self.low[0], self.high[0] + 0.01, self.cell)
        zs = np.arange(self.low[1], self.high[1] + 0.01, self.cell)
        x, z = np.meshgrid(xs, zs)
        points = np.stack([x.ravel(), z.ravel()], 1)
        y = self.height(points)
        e = 0.2
        slope_x = (self.height(points + [e, 0]) - self.height(points - [e, 0])) / (2 * e)
        slope_z = (self.height(points + [0, e]) - self.height(points - [0, e])) / (2 * e)
        normals = np.stack([-slope_x, np.ones_like(y), -slope_z], 1)
        normals /= np.linalg.norm(normals, axis=1)[:, None]
        positions = np.stack([points[:, 0], y, points[:, 1]], 1)
        edge = self.near(points) + (self.bump(points, 23.0) - 0.5) * 2.4
        dirt = np.clip((self.width + 0.7 - edge) / 1.2, 0, 1)
        nx, nz = len(xs), len(zs)
        i = (np.arange(nz - 1)[:, None] * nx + np.arange(nx - 1)[None, :]).ravel()
        indices = np.stack([i, i + nx, i + 1, i + 1, i + nx, i + nx + 1], 1).ravel()
        kit.add("Ground", positions, normals, points / 4.0, indices, dirt)
        self.surface = (positions, indices)

    def scatter_grass(self, count, reach=9.0):
        made = 0
        while made < count:
            p = np.array([rng.uniform(self.low[0] + 1, self.high[0] - 1), rng.uniform(self.low[1] + 1, self.high[1] - 1)])
            near = self.near(p[None])[0]
            if self.width + 0.6 < near < reach and not is_blocked(p):
                size = rng.uniform(0.5, 0.95)
                before = len(kit.parts.get("Grass", []))
                kit.grass(p[0], p[1], size)
                for piece in kit.parts["Grass"][before:]:
                    piece[0][:, 1] += self.height(p)[0] - 0.03
                made += 1


def tall_grass(ground, x, z, width, depth):
    """A patch where there are random battles: its EncounterZone3D has the same size."""
    for cx in np.arange(x - width / 2 + 0.3, x + width / 2, 0.62):
        for cz in np.arange(z - depth / 2 + 0.3, z + depth / 2, 0.62):
            p = np.array([cx, cz]) + rng.uniform(-0.25, 0.25, 2)
            if not is_blocked(p):
                before = len(kit.parts.get("Grass", []))
                kit.grass(p[0], p[1], rng.uniform(1.0, 1.35))
                for piece in kit.parts["Grass"][before:]:
                    piece[0][:, 1] += ground.height(p)[0] - 0.03


def is_blocked(p, margin=0.3):
    return any(l[0] - margin < p[0] < h[0] + margin and l[2] - margin < p[1] < h[2] + margin for l, h in kit.occluders)


def tube(name, bottom, top, r0, r1, sides=7, rows=1, scale=1.0):
    """A cone or a trunk between two points."""
    bottom, top = np.asarray(bottom, float), np.asarray(top, float)
    angle = np.linspace(0, 2 * np.pi, sides + 1)
    ring = np.stack([np.sin(angle), np.zeros(sides + 1), np.cos(angle)], 1)
    t = np.linspace(0, 1, rows + 1)
    positions = np.concatenate([bottom + (top - bottom) * k + ring * (r0 + (r1 - r0) * k) for k in t])
    length = np.linalg.norm(top - bottom)
    uv = np.stack([np.tile(np.linspace(0, 2, sides + 1), rows + 1), np.repeat(t, sides + 1) * -length / scale], 1)
    normals = ring + UP * (r0 - r1) / max(length, 0.01)
    normals /= np.linalg.norm(normals, axis=1)[:, None]
    i = (np.arange(rows)[:, None] * (sides + 1) + np.arange(sides)[None, :]).ravel()
    kit.add(name, positions, np.tile(normals, (rows + 1, 1)), uv,
            np.stack([i, i + 1, i + sides + 2, i, i + sides + 2, i + sides + 1], 1).ravel())


def tree(x, z, y=0.0, size=1.0, collide=True):
    """A trunk and cards of leaves. The normals of the leaves point out from the middle, so the crown looks round."""
    tall = rng.uniform(2.2, 3.0) * size
    lean = rng.uniform(-0.25, 0.25, 2) * size
    top = np.array([x + lean[0], y + tall, z + lean[1]])
    tube("Bark", (x, y - 0.3, z), top, 0.26 * size, 0.13 * size, rows=2, scale=1.5)
    middle = top + UP * 0.75 * size
    for k in range(9):
        direction = rng.normal(size=3) * [1, 0.7, 1]
        direction /= np.linalg.norm(direction)
        center = middle + direction * rng.uniform(0.35, 0.95) * size * [1, 0.75, 1]
        turn = rng.uniform(0, np.pi)
        right = np.array([np.cos(turn), rng.uniform(-0.25, 0.25), np.sin(turn)])
        up = np.array([rng.uniform(-0.3, 0.3), 1, rng.uniform(-0.3, 0.3)])
        r = rng.uniform(0.95, 1.25) * size
        corners = np.array([center - right * r - up * r, center + right * r - up * r, center + right * r + up * r, center - right * r + up * r])
        normals = corners - middle + UP * 0.8 * size
        normals /= np.linalg.norm(normals, axis=1)[:, None]
        kit.add("Leaves", corners, normals, [[0, 1], [1, 1], [1, 0], [0, 0]], [0, 1, 2, 0, 2, 3])
    r = 0.9 * size
    kit.occluders.append((middle - r * np.array([1, 0.6, 1]), middle + r * np.array([1, 0.6, 1])))
    kit.occluders.append((np.array([x - 0.2, y, z - 0.2]), np.array([x + 0.2, y + tall, z + 0.2])))
    if collide:
        solid(x, z, 0.6 * size, 0.6 * size, y + 3)


def rock(x, z, y=0.0, size=1.0, collide=True):
    """A ball of a few faces pushed in and out."""
    rows, sides = 5, 8
    bumps = rng.uniform(0.75, 1.15, (rows + 1, sides))
    v, u = np.meshgrid(np.linspace(0, np.pi, rows + 1), np.linspace(0, 2 * np.pi, sides + 1), indexing="ij")
    r = bumps[:, np.arange(sides + 1) % sides] * size
    r[0], r[-1] = r[0].mean(), r[-1].mean()
    normals = np.stack([np.sin(v) * np.sin(u), np.cos(v), np.sin(v) * np.cos(u)], -1).reshape(-1, 3)
    positions = normals * r.reshape(-1, 1) * [1.0, 0.7, 0.85] + [x, y + size * 0.2, z]
    i = (np.arange(rows)[:, None] * (sides + 1) + np.arange(sides)[None, :]).ravel()
    n = sides + 1
    kit.add("Rock", positions, normals, positions[:, [0, 1]] * 0.4 + positions[:, [2, 2]] * 0.3,
            np.stack([i, i + n, i + n + 1, i, i + n + 1, i + 1], 1).ravel())
    s = size * 0.7
    kit.occluders.append((np.array([x - s, y - 0.2, z - s]), np.array([x + s, y + s * 0.8, z + s])))
    if collide:
        solid(x, z, size * 1.7, size * 1.5, y + size)


def card(name, origin, u, v, uv):
    """A quad that shows a part of its texture: (left, top, right, bottom)."""
    origin, u, v = (np.asarray(a, float) for a in (origin, u, v))
    normal = np.cross(u, v)
    normal /= np.linalg.norm(normal)
    l, t, r, b = uv
    kit.add(name, [origin, origin + u, origin + u + v, origin + v], [normal] * 4, [[l, b], [r, b], [r, t], [l, t]], [0, 1, 2, 0, 2, 3])


def house(x, z, w=6.0, d=5.0, h=2.8, front="S"):
    """A house with a gable roof. The door is on the front, S or N."""
    low, high = np.array([x - w / 2, 0, z - d / 2]), np.array([x + w / 2, h, z + d / 2])
    kit.box("Stone", low - [0.12, 0, 0.12], [high[0] + 0.12, 0.4, high[2] + 0.12], scale=2.0, size=0.8, faces="NSEWU", solid=False)
    X, Y, Z = np.diag([w, h, d])
    for origin, u in ((low + Z, X), (low + X, -X), (low + X + Z, -Z), (low, Z)):
        along = max(1, round(np.linalg.norm(u) / 2.8))
        for k in range(along):
            kit.quad("House", origin + u * k / along, u / along, Y, 0.8, 1, uvs=True)
    kit.occluders.append((low, high))
    kit.solids.append((low, high + UP * 2))
    # The roof hangs over the walls. The gable triangles close the ends.
    tall, over = d * 0.55, 0.55
    ridge = h + tall
    side = np.hypot(d / 2 + over, tall * (d / 2 + over) / (d / 2))
    drop = tall * over / (d / 2)
    for sign in (1, -1):
        start = np.array([x - sign * (w / 2 + over), h - drop, z + sign * (d / 2 + over)])
        u = np.array([sign * (w + 2 * over), 0, 0])
        v = np.array([0, tall + drop, -sign * (d / 2 + over)])
        n = max(1, round(side / 0.8))
        columns = max(1, round((w + 2 * over) / 0.8))
        a, b = np.meshgrid(np.linspace(0, 1, columns + 1), np.linspace(0, 1, n + 1))
        a, b = a.ravel()[:, None], b.ravel()[:, None]
        positions = start + u * a + v * b
        normal = np.cross(u, v)
        normal /= np.linalg.norm(normal)
        i = (np.arange(n)[:, None] * (columns + 1) + np.arange(columns)[None, :]).ravel()
        front_faces = np.stack([i, i + 1, i + columns + 2, i, i + columns + 2, i + columns + 1], 1).ravel()
        uv = np.hstack([a * (w + 2 * over) / 2.4, -b * side / 2.4])
        kit.add("Roof", positions, np.tile(normal, (len(positions), 1)), uv, front_faces)
        kit.add("Wood", positions - normal * 0.12, np.tile(-normal, (len(positions), 1)), uv, front_faces[::-1])
        for k in (0, 1):  # the thick edge at the gables
            a0 = start + u * k
            kit.quad("Wood", a0 - normal * 0.12 if k == 0 else a0, *( (v, normal * 0.12) if k == 0 else (v, -normal * 0.12)), 1.0, 1.5)
        kit.quad("Wood", start - normal * 0.12, u, normal * 0.12, 1.0, 1.5)
    for sign in (1, -1):
        px = x + sign * w / 2
        points = np.array([[px, h, z + sign * d / 2], [px, h, z - sign * d / 2], [px, ridge, z]])
        kit.add("Plaster", points, [[sign, 0, 0]] * 3, points[:, [2, 1]] / 3, [0, 1, 2])
    f = 1 if front == "S" else -1
    edge = z + f * (d / 2 + 0.03)
    card("Openings", (x - f * 0.55, 0.05, edge), (f * 1.1, 0, 0), (0, 2.1, 0), (0.5, 0, 1, 1))
    kit.box("Stone", (x - 0.8, 0, min(edge, edge + f * 0.7)), (x + 0.8, 0.12, max(edge, edge + f * 0.7)), size=0.6, faces="NSEWU", solid=False)
    for dx in (-1, 1):
        card("Openings", (x + dx * w * 0.32 - f * 0.45, 1.0, edge), (f * 0.9, 0, 0), (0, 1.15, 0), (0, 0, 0.5, 1))
    for sign in (1, -1):
        card("Openings", (x + sign * (w / 2 + 0.03), 1.0, z + sign * 0.45), (0, 0, -sign * 0.9), (0, 1.15, 0), (0, 0, 0.5, 1))
    kit.box("Stone", (x + w * 0.22, h + 0.4, z - f * d * 0.3 - 0.35), (x + w * 0.22 + 0.7, ridge + 0.5, z - f * d * 0.3 + 0.35), scale=1.6, size=0.7, faces="NSEWU", solid=False)


def fence(a, b):
    a, b = np.asarray(a, float), np.asarray(b, float)
    length = np.linalg.norm(b - a)
    count = max(1, round(length / 1.6))
    way = (b - a) / length
    for k in range(count + 1):
        p = a + (b - a) * k / count
        kit.box("Wood", (p[0] - 0.08, -0.1, p[1] - 0.08), (p[0] + 0.08, 1.0, p[1] + 0.08), size=0.6, faces="NSEWU", solid=False)
    for y in (0.4, 0.75):
        n = np.array([-way[1], way[0]]) * 0.04
        for s in (1, -1):
            start = (a if s == 1 else b) - n * s
            u = (b - a) * s
            kit.quad("Wood", (start[0] - 2 * 0 , y, start[1]), (u[0], 0, u[1]), (0, 0.12, 0), 1.6, 1.4)
        kit.quad("Wood", (a[0] - n[0], y + 0.12, a[1] - n[1]), (b[0] - a[0], 0, b[1] - a[1]), (2 * n[0], 0, 2 * n[1]), 1.6, 1.4)
    middle = (a + b) / 2
    solid(middle[0], middle[1], abs(b[0] - a[0]) + 0.25, abs(b[1] - a[1]) + 0.25, 1.4)


def well(x, z):
    sides = 10
    tube("Stone", (x, 0, z), (x, 0.8, z), 0.95, 0.9, sides, 2)
    angle = np.linspace(0, 2 * np.pi, sides + 1)
    ring = np.stack([np.sin(angle), np.zeros(sides + 1), np.cos(angle)], 1)
    outer, inner = ring * 0.9 + [x, 0.8, z], ring * 0.65 + [x, 0.8, z]
    i = np.arange(sides)
    n = sides + 1
    kit.add("Stone", np.concatenate([outer, inner]), np.tile(UP, (2 * n, 1)), np.concatenate([outer, inner])[:, [0, 2]] / 2,
            np.stack([i, i + 1, i + n + 1, i, i + n + 1, i + n], 1).ravel())
    water = np.concatenate([[[x, 0.45, z]], ring * 0.65 + [x, 0.45, z]])
    kit.add("Water", water, np.tile(UP, (n + 1, 1)), water[:, [0, 2]], np.stack([i * 0, i + 1, i + 2], 1).ravel())
    inside = np.concatenate([ring * 0.65 + [x, 0.45, z], inner])
    kit.add("Stone", inside, np.concatenate([-ring, -ring]), np.stack([np.tile(angle, 2), inside[:, 1]], 1),
            np.stack([i, i + n + 1, i + 1, i, i + n, i + n + 1], 1).ravel())
    for s in (-1, 1):
        kit.box("Wood", (x + s * 0.8 - 0.07, 0.7, z - 0.07), (x + s * 0.8 + 0.07, 2.2, z + 0.07), size=0.6, solid=False)
    kit.box("Wood", (x - 0.85, 2.1, z - 0.05), (x + 0.85, 2.2, z + 0.05), size=0.6, solid=False)
    solid(x, z, 1.7, 1.7, 1.5)
    kit.occluders.append((np.array([x - 0.8, 0, z - 0.8]), np.array([x + 0.8, 0.7, z + 0.8])))


def forest(ground, count, near, far, size=(0.9, 1.5), gap=2.4, collide=True, keep_out=()):
    """Trees between two distances from the paths."""
    placed = []
    tries = 0
    while len(placed) < count and tries < count * 60:
        tries += 1
        p = np.array([rng.uniform(ground.low[0] + 1, ground.high[0] - 1), rng.uniform(ground.low[1] + 1, ground.high[1] - 1)])
        away = ground.near(p[None])[0]
        if not near < away < far or is_blocked(p, 1.2) or any(np.linalg.norm(p - q) < gap for q in placed) \
                or any(np.linalg.norm(p - np.array(q[:2])) < q[2] for q in keep_out):
            continue
        placed.append(p)
        tree(p[0], p[1], ground.height(p)[0], rng.uniform(*size), collide)


def border(low, high, height=6.0):
    """Invisible walls around a map."""
    (x0, z0), (x1, z1) = low, high
    solid((x0 + x1) / 2, z0, x1 - x0, 1, height)
    solid((x0 + x1) / 2, z1, x1 - x0, 1, height)
    solid(x0, (z0 + z1) / 2, 1, z1 - z0, height)
    solid(x1, (z0 + z1) / 2, 1, z1 - z0, height)


def save(name, *surfaces):
    print(name)
    kit.write_glb(OUT / f"meshes/{name}.glb", surfaces)
    kit.clear()


# --- Maps -----------------------------------------------------------------------------------------


def make_town():
    """The gate to the road is at the north (-Z)."""
    square = [(-3, 2), (3, 2), (3, 5), (-3, 5), (-3, 2)]
    ground = Ground((-30, -32), (30, 26), [[(0, -32), (0, -14), (0, 2)], square, [(-11, 3), (0, 3.5), (11, 3)], [(0, 4), (0, 14)],
                    [(-9, -8), (0, -7), (9, -8)]], flat=9.0, hills=3.0)
    house(-11, -1, 6.5, 5.2)
    house(11, -1, 7.5, 5.6, 3.0)
    house(-9.5, -12.5, 5.5, 4.8)
    house(9.5, -12.5, 5.5, 4.8)
    house(0, 17.5, 8.0, 6.0, 3.2, front="N")
    well(0, 3.5)
    fence((-15, -16.5), (-3, -16.5))
    fence((3, -16.5), (15, -16.5))
    fence((-15.5, -16), (-15.5, 12))
    fence((15.5, -16), (15.5, 12))
    fence((-15, 12.5), (-5, 12.5))
    fence((5, 12.5), (15, 12.5))
    solid(0, 21, 32, 1)
    # The gate.
    for s in (-1, 1):
        kit.box("Stone", (s * 2.9 - 0.45, 0, -17), (s * 2.9 + 0.45, 3.2, -16.1), scale=1.8, size=0.6, faces="NSEWU")
    kit.box("Wood", (-3.6, 3.2, -16.85), (3.6, 3.5, -16.25), scale=1.4, size=0.6)
    for x, z in ((-6, 0.5), (-5.3, 0.4), (6.4, 1.0), (14, 1.5), (13.3, 2.2)):
        kit.box("Wood", (x - 0.35, 0, z - 0.35), (x + 0.35, 0.7, z + 0.35), scale=0.8, size=0.4, faces="NSEWU")
    # Only the road leads out.
    for s in (-1, 1):
        solid(s * 4.2, -24, 1, 16)
    solid(0, -31, 10, 1)
    for x, z in ((-5.5, 8.5), (6, 8.5), (-13, 7.5), (13, 8), (-13.5, -7), (13.5, -7)):
        tree(x, z, 0, 1.1)
    forest(ground, 70, 5.5, 30, keep_out=[(0, 0, 18)])
    ground.build()
    ground.scatter_grass(230, 13)
    save("town", ground.surface)


ROAD = [(0, 40), (0, 28), (-7, 18), (-8, 8), (2, 0), (9, -8), (8, -18), (-2, -26), (-4, -36), (0, -46), (0, -58)]
TALL_GRASS = [(5, 30, 5, 9), (-2, 13, 5, 7), (3, -12, 5, 7), (2, -34, 5, 7)]
# The last one is where the party camps.
CLEARINGS = [[(-8, 12), (-17, 11)], [(9, -12), (18, -13)], [(-3, -31), (-13, -33)], [(-1, -48), (9, -48.5)]]


def make_road():
    """From the town, at the south, to the ruins."""
    ground = Ground((-34, -66), (34, 46), [ROAD, *CLEARINGS], width=1.7, flat=5.0, hills=5.0)
    for x, z in ((-17.5, 9), (18.5, -11), (-14, -35)):
        rock(x, z, 0, 0.8)
    for x, z, size in ((4, 24, 1.1), (-12.5, 17, 0.9), (13.6, -5, 1.3), (3, -21, 1.0), (-9, -40, 1.2), (12.5, -45.5, 0.9)):
        rock(x, z, ground.height((x, z))[0], size)
    # The gate of the ruins.
    for s in (-1, 1):
        kit.pillar(s * 2.6, -54, 4.2, broken=s > 0)
        kit.box("Stone", (s * 6.5 - 3.2, -0.5, -55), (s * 6.5 + 3.2, 3.6 - s * 0.6, -54), scale=3.0, faces="NSEWU")
        kit.box("Stone", (s * 14 - 4.2, -0.5, -55.5), (s * 14 + 4.2, 5.4 + s, -54.2), scale=3.0, faces="NSEWU")
    kit.box("Stone", (-3.2, -0.5, -66), (3.2, 6.5, -60), scale=3.0, size=0.8, faces="SEWU")
    kit.box("Trim", (-1.6, 0, -60.1), (1.6, 3.4, -59.7), size=0.6, faces="SEWU")
    kit.box("Black", (-1.15, 0, -59.72), (1.15, 2.9, -59.65), size=0.8, faces="S")
    # Nothing between the camera and the camp.
    camp = [(9, -41.5, 5.5)]
    forest(ground, 60, 5.6, 9.5, gap=2.6, keep_out=camp)
    forest(ground, 110, 9.5, 26, (1.1, 1.8), gap=3.0, collide=False, keep_out=camp)
    ground.build()
    # The hills can't be climbed.
    walls = []
    for a, b in edge_segments(ground, 7.6):
        walls.append((np.array([[a[0], -1, a[1]], [b[0], -1, b[1]], [b[0], 9, b[1]], [a[0], 9, a[1]]]), [0, 1, 2, 0, 2, 3, 0, 2, 1, 0, 3, 2]))
    border((-33, -61), (33, 45))
    ground.scatter_grass(420, 8)
    for patch in TALL_GRASS:
        tall_grass(ground, *patch)
    save("road", ground.surface, *walls)


def edge_segments(ground, distance, cell=1.0):
    """The line at a distance from the paths, as short pieces."""
    xs = np.arange(ground.low[0], ground.high[0] + 0.01, cell)
    zs = np.arange(ground.low[1], ground.high[1] + 0.01, cell)
    x, z = np.meshgrid(xs, zs)
    value = (ground.near(np.stack([x.ravel(), z.ravel()], 1)) - distance).reshape(x.shape)
    for j in range(len(zs) - 1):
        for i in range(len(xs) - 1):
            corners = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            hits = []
            for (ai, aj), (bi, bj) in zip(corners, corners[1:] + corners[:1]):
                a, b = value[aj, ai], value[bj, bi]
                if (a < 0) != (b < 0):
                    t = a / (a - b)
                    hits.append((xs[ai] + (xs[bi] - xs[ai]) * t, zs[aj] + (zs[bj] - zs[aj]) * t))
            for k in range(0, len(hits) - 1, 2):
                yield hits[k], hits[k + 1]


def hall(low, high, height, gaps=""):
    """A stone room. `gaps` are the sides with an opening in the middle, 3 metres wide."""
    (x0, z0), (x1, z1) = low, high
    kit.quad("Floor", (x0, 0, z1), (x1 - x0, 0, 0), (0, 0, z0 - z1), 0.8, 3.0)
    solid((x0 + x1) / 2, (z0 + z1) / 2, x1 - x0 + 2, z1 - z0 + 2, 0, -1)
    middle = (x0 + x1) / 2
    for name, z, y0, y1 in (("N", z0, z0 - 0.8, z0), ("S", z1, z1, z1 + 0.8)):
        pieces = [(x0 - 0.8, middle - 1.6), (middle + 1.6, x1 + 0.8)] if name in gaps else [(x0 - 0.8, x1 + 0.8)]
        for a, b in pieces:
            kit.box("Stone", (a, 0, y0), (b, height, y1), scale=3.0, size=0.8, faces="NSEWU")
    for x, a, b in ((x0, x0 - 0.8, x0), (x1, x1, x1 + 0.8)):
        kit.box("Stone", (a, 0, z0), (b, height, z1), scale=3.0, size=0.8, faces="NSEWU")


def make_ruins():
    """An entrance, a corridor and the hall of the boss, going north."""
    hall((-5, 8), (5, 23), 4.0, "N")
    # The way out.
    kit.box("Trim", (-1.6, 0, 22.8), (1.6, 3.2, 23.2), size=0.6, faces="NEWU", solid=False)
    kit.box("Black", (-1.15, 0, 22.75), (1.15, 2.8, 22.82), size=0.8, faces="N", solid=False)
    hall((-1.6, -4), (1.6, 7.2), 3.6, "NS")
    hall((-9, -25), (9, -4.8), 5.2, "S")
    for z in (-8.5, -13.5, -18.5):
        for s in (-1, 1):
            kit.pillar(s * 5.6, z, 4.2, broken=(z == -13.5 and s > 0))
    # The throne.
    kit.box("Trim", (-3, 0, -25), (3, 0.3, -21.6), size=0.5, faces="NSEWU", solid=False)
    kit.box("Trim", (-1, 0.3, -24.8), (1, 0.8, -23.6), size=0.4, faces="NSEWU")
    kit.box("Trim", (-1, 0.8, -24.8), (1, 3.0, -24.4), size=0.4, faces="NSEWU")
    for x, z, w in ((-4, 9.5, 0.7), (4.2, 20.5, 0.8), (3.6, 9.3, 0.5), (-7.8, -6, 0.9), (7.6, -22.5, 0.8)):
        kit.box("Stone", (x - w / 2, 0, z - w / 2), (x + w / 2, w * 0.8, z + w / 2), scale=1.5, size=0.4, faces="NSEWU")
    kit.box("Trim", (-0.45, 0, 13.2), (0.45, 0.5, 14.1), size=0.3, faces="NSEWU")
    save("ruins")


def make_stage_field():
    """Battles on the road. The party is at the south."""
    ground = Ground((-22, -26), (22, 20), [[(-22, 1), (22, -1)]], width=1.6, flat=8.0, hills=5.0, seed=4)
    for x, z, size in ((-8, -6.5, 1.0), (8.5, -7.5, 0.8), (9, 6, 0.7)):
        rock(x, z, 0, size, False)
    forest(ground, 34, 9.0, 24, (1.0, 1.6), collide=False, keep_out=[(4, 11, 7)])
    ground.build()
    ground.scatter_grass(170, 12)
    # Nobody stands in the grass.
    kit.solids.clear()
    save("stage_field")


def make_stage_ruins():
    kit.quad("Floor", (-14, 0, 13), (28, 0, 0), (0, 0, -25), 0.8, 3.0)
    kit.box("Stone", (-15, 0, -12.8), (15, 5.4, -12), scale=3.0, size=0.8, faces="SU")
    kit.box("Stone", (-14.8, 0, -12), (-14, 5.4, 13), scale=3.0, size=0.8, faces="EU")
    kit.box("Stone", (14, 0, -12), (14.8, 5.4, 13), scale=3.0, size=0.8, faces="WU")
    for x in (-9, -3.6, 3.6, 9):
        kit.pillar(x, -9.6, 4.4, broken=x == 3.6)
    for x, z in ((-10.5, -3), (10.5, -3)):
        kit.pillar(x, z, 4.4)
    kit.solids.clear()
    save("stage_ruins")


# --- Things of the events -------------------------------------------------------------------------


def lathe(name, points, middle=(0, 0, 0), sides=10, depth=1.0):
    """Turns a line of (radius, height) around the vertical axis. `depth` flattens it from the front."""
    points = np.asarray(points, float)
    angle = np.linspace(0, 2 * np.pi, sides + 1)
    ring = np.stack([np.sin(angle), np.zeros(sides + 1), np.cos(angle) * depth], 1)
    slope = np.gradient(points, axis=0)
    positions, normals, uvs = [], [], []
    for (radius, height), (across, up) in zip(points, slope):
        positions.append(ring * radius + UP * height + np.asarray(middle, float))
        normal = np.stack([np.sin(angle) * depth, np.zeros(sides + 1), np.cos(angle)], 1) * up - UP * across
        normals.append(normal / np.maximum(np.linalg.norm(normal, axis=1), 1e-6)[:, None])
        uvs.append(np.stack([np.linspace(0, 1, sides + 1), np.full(sides + 1, -height)], 1))
    i = (np.arange(len(points) - 1)[:, None] * (sides + 1) + np.arange(sides)[None, :]).ravel()
    kit.add(name, np.concatenate(positions), np.concatenate(normals), np.concatenate(uvs),
            np.stack([i, i + 1, i + sides + 2, i, i + sides + 2, i + sides + 1], 1).ravel())


def sheet(name, corners, size=0.45):
    """Cloth between four corners (or three, repeating one), seen from both sides."""
    a, b, c, d = (np.asarray(p, float) for p in corners)
    n = max(1, round(max(np.linalg.norm(b - a), np.linalg.norm(d - a)) / size))
    u, v = (k.ravel()[:, None] for k in np.meshgrid(np.linspace(0, 1, n + 1), np.linspace(0, 1, n + 1)))
    positions = (a * (1 - u) + b * u) * (1 - v) + (d * (1 - u) + c * u) * v
    normal = np.cross(b - a, d - a) + np.cross(c - b, d - b)
    normal /= np.linalg.norm(normal)
    i = (np.arange(n)[:, None] * (n + 1) + np.arange(n)[None, :]).ravel()
    index = np.stack([i, i + 1, i + n + 2, i, i + n + 2, i + n + 1], 1).ravel()
    for side in (1, -1):
        kit.add(name, positions + normal * side * 0.006, np.tile(normal * side, (len(positions), 1)), np.hstack([u, v]) * 1.5, index[::side])


def make_camp():
    """A ring of stones for the fire, mats to sit on, and a tent behind them. The front is +Z."""
    for k in range(9):
        angle = k / 9 * 2 * np.pi
        rock(np.sin(angle) * 0.52, np.cos(angle) * 0.52, -0.02, rng.uniform(0.13, 0.17), collide=False)
    for x, z in ((-0.62, -1.4), (0.62, -1.4), (-1.5, -0.25), (1.5, -0.25)):
        turn = np.arctan2(x, z)
        out, across = np.array([np.sin(turn), 0, np.cos(turn)]), np.array([np.cos(turn), 0, -np.sin(turn)])
        middle = np.array([x, 0.025, z]) + out * 0.08
        kit.quad("Mat", middle - out * 0.42 - across * 0.45, across * 0.9, out * 0.84, 0.3, 1.0)
        for piece in kit.parts["Mat"][-1:]:
            # Always seen from above.
            if piece[1][0, 1] < 0:
                piece[1] *= -1
                piece[3] = piece[3][::-1]
    # The tent.
    x, z, half, long, tall = 0.0, -4.4, 1.35, 2.5, 1.75
    front, back = z + long / 2, z - long / 2
    ridge, far = np.array([x, tall, front + 0.15]), np.array([x, tall, back])
    for s in (-1, 1):
        low, low_far = np.array([x + s * half, 0, front]), np.array([x + s * half, 0, back])
        middle, middle_far = (ridge + low) / 2 - [s * 0.09, 0.05, 0], (far + low_far) / 2 - [s * 0.09, 0.05, 0]
        sheet("Canvas", (low, low_far, middle_far, middle)[::s])
        sheet("Canvas", (middle, middle_far, far, ridge)[::s])
        sheet("Canvas", (low_far, [x, 0, back], far, far)[::s])
        # The flaps are open.
        sheet("Canvas", (low, [x + s * half * 0.62, 0, front + 0.3], ridge, ridge)[::s])
        tube("Wood", (x + s * 0.16, 0, front + 0.2), (x - s * 0.07, tall + 0.2, front + 0.13), 0.035, 0.03, 5)
        for at in (front, back):
            tube("Wood", (x + s * (half + 0.3), -0.05, at), (x + s * (half + 0.36), 0.16, at), 0.03, 0.03, 5)
    solid(x, z, half * 1.8, long * 0.96, 1.5)
    kit.occluders.append((np.array([x - half * 0.5, 0, back + 0.2]), np.array([x + half * 0.5, tall * 0.5, front - 0.2])))
    # A pile of firewood.
    for k, (dx, y) in enumerate(((0, 0.09), (0.19, 0.09), (0.38, 0.09), (0.1, 0.25), (0.29, 0.25))):
        log(2.0 + dx, y, -3.3 + 0.04 * (k % 2), 0.72, 0.09)
    solid(2.2, -2.95, 0.6, 0.7, 0.3)
    save("camp")


def log(x, y, z, length, radius, sides=6):
    """A piece of wood that lies along Z."""
    angle = np.linspace(0, 2 * np.pi, sides + 1)
    ring = np.stack([np.cos(angle), np.sin(angle), np.zeros(sides + 1)], 1)
    positions = np.concatenate([ring * radius + [x, y, z], ring * radius + [x, y, z + length]])
    i = np.arange(sides)
    n = sides + 1
    kit.add("Bark", positions, np.tile(ring, (2, 1)), np.stack([np.tile(np.linspace(0, 1, n), 2), np.repeat([0, 1], n)], 1),
            np.stack([i, i + 1, i + n + 1, i, i + n + 1, i + n], 1).ravel())
    for at, way in ((z, -1), (z + length, 1)):
        end = np.concatenate([[[x, y, at]], ring * radius + [x, y, at]])
        kit.add("Wood", end, np.tile([0, 0, float(way)], (n + 1, 1)), end[:, :2] * 2, np.stack([i * 0, i + 1, i + 2], 1).ravel()[::way])


def make_statue():
    """A winged guardian who prays, on a pedestal. The front is +Z."""
    for half, low, high in ((0.62, 0, 0.18), (0.48, 0.18, 0.72), (0.55, 0.72, 0.84)):
        kit.box("Stone" if half == 0.48 else "Trim", (-half, low, -half), (half, high, half), scale=1.4, size=0.3, faces="NSEWU", solid=False)
    solid(0, 0, 1.24, 1.24, 2.4, 0)
    y = 0.84
    # The robe has folds, so its edge isn't round.
    lathe("Marble", [(0.36, y), (0.33, y + 0.05), (0.27, y + 0.35), (0.215, y + 0.7), (0.165, y + 0.92), (0.2, y + 1.08), (0.225, y + 1.2),
                     (0.17, y + 1.32), (0.065, y + 1.38), (0.055, y + 1.45)], sides=12, depth=0.78)
    for piece in kit.parts["Marble"]:
        angle = np.arctan2(piece[0][:, 0], piece[0][:, 2])
        fold = np.clip((y + 0.9 - piece[0][:, 1]) / 0.9, 0, 1) * 0.1 * np.cos(angle * 6)
        piece[0][:, [0, 2]] *= (1 + fold)[:, None]
    head = y + 1.57
    lathe("Marble", [(0.0, head - 0.15), (0.065, head - 0.13), (0.105, head - 0.05), (0.115, head + 0.03), (0.09, head + 0.11), (0.0, head + 0.145)], (0, 0, 0.015), 10)
    # The hair falls on the back.
    lathe("Marble", [(0.1, head - 0.42), (0.14, head - 0.25), (0.135, head), (0.115, head + 0.11), (0.0, head + 0.17)], (0, 0, -0.045), 8, 0.8)
    for s in (-1, 1):
        shoulder, elbow, hand = (s * 0.2, y + 1.25, 0.0), (s * 0.25, y + 0.98, 0.13), (s * 0.02, y + 1.13, 0.26)
        tube("Marble", elbow, shoulder, 0.06, 0.062, 7)
        limb(elbow, hand, 0.062, 0.034)
        # Three rows of feathers.
        root = np.array([s * 0.07, y + 1.2, -0.15])
        for reach, rise, drop, back in ((0.78, 0.62, 0.0, -0.32), (0.74, 0.18, -0.02, -0.26), (0.56, -0.3, -0.04, -0.2)):
            tip = root + [s * reach, rise, back]
            sheet("Marble", (root + [0, 0.12, drop], tip + [0, 0.1, 0], tip - [s * 0.12, 0.26, 0], root - [0, 0.24, -drop])[::s], 0.3)
    limb((0, y + 1.1, 0.25), (0, y + 1.25, 0.275), 0.04, 0.014)
    save("statue")


def limb(start, end, r0, r1, sides=7):
    """A tube in any direction."""
    start, end = np.asarray(start, float), np.asarray(end, float)
    way = (end - start) / np.linalg.norm(end - start)
    across = np.cross(way, [0.0, 0, 1] if abs(way[2]) < 0.9 else [1.0, 0, 0])
    across /= np.linalg.norm(across)
    other = np.cross(way, across)
    angle = np.linspace(0, 2 * np.pi, sides + 1)[:, None]
    ring = across * np.cos(angle) + other * np.sin(angle)
    i, n = np.arange(sides), sides + 1
    kit.add("Marble", np.concatenate([start + ring * r0, end + ring * r1]), np.tile(ring, (2, 1)),
            np.stack([np.tile(np.linspace(0, 1, n), 2), np.repeat([0, 0.4], n)], 1), np.stack([i, i + n + 1, i + 1, i, i + n, i + n + 1], 1).ravel()[::-1])


if __name__ == "__main__":
    make_textures()
    make_ground_textures()
    chosen = sys.argv[1:]
    for name in ("town", "road", "ruins", "stage_field", "stage_ruins", "camp", "statue"):
        if not chosen or name in chosen:
            rng = np.random.default_rng(3)
            globals()[f"make_{name}"]()
