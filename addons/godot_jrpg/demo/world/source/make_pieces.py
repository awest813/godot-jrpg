#!/usr/bin/env python3
"""Makes the pieces to build maps with: houses, walls, trees, paths, furniture.

    python3 make_pieces.py [names...]

Each one is a file in pieces/<group>/, and the editor shows them in the dock "Pieces". They stand on the origin, look to +Z,
and what goes on the grid has its ends on whole metres, so its neighbours meet. Needs numpy and Pillow.
"""
import json
import sys

import numpy as np
from PIL import Image, ImageDraw

import make_world as world
from make_world import OUT, card, kit, lathe, sheet, solid, tube

UP = np.array([0.0, 1, 0])
MATERIALS = "res://addons/godot_jrpg/demo/world/materials/"
## A post and the one of the next wall are in the same place, so they must look the same after a turn.
POST = 0.45


def make_flowers_texture():
    """Two bunches of flowers on their stems."""
    picture = Image.new("RGBA", (128, 128))
    draw = ImageDraw.Draw(picture)
    random = np.random.default_rng(21)
    heads = []
    for _ in range(26):
        x, y = random.uniform(10, 118), random.uniform(16, 70)
        draw.line([(64 + (x - 64) * 0.5, 128), (x, y)], fill=(58, int(random.uniform(92, 122)), 44, 255), width=3)
        heads.append((x, y))
    for x, y in heads:
        colour = [(238, 226, 214), (232, 186, 84), (206, 108, 128)][random.integers(3)]
        r = random.uniform(5, 7.5)
        for k in range(5):
            a = k / 5 * 2 * np.pi + x
            px, py = x + np.cos(a) * r * 0.75, y + np.sin(a) * r * 0.75
            draw.ellipse([px - r * 0.6, py - r * 0.6, px + r * 0.6, py + r * 0.6], fill=(*colour, 255))
        draw.ellipse([x - 2.5, y - 2.5, x + 2.5, y + 2.5], fill=(150, 98, 44, 255))
    picture.save(OUT / "textures/flowers.png", optimize=True)


# --- Parts ----------------------------------------------------------------------------------------


def post(name, x, z, half, height, cap=0.18, scale=2.0):
    """A square post with a low point. It looks the same after a quarter of a turn."""
    rows = max(1, round(height / 0.8))
    for k in range(4):
        turn = np.array([[0, 0, 1], [1, 0, 0], [0, 0, -1], [-1, 0, 0]][k], float)
        across = np.array([turn[2], 0, -turn[0]])
        t = np.linspace(0, 1, rows + 1)
        positions = np.array([[x, 0, z] + turn * half + across * half * s + UP * height * h for h in t for s in (-1, 1)])
        uv = np.array([[(s + 1) * half / scale, -height * h / scale] for h in t for s in (-1, 1)])
        i = np.arange(rows) * 2
        kit.add(name, positions, np.tile(turn, (len(positions), 1)), uv, np.stack([i, i + 1, i + 3, i, i + 3, i + 2], 1).ravel())
        edge = positions[-2:]
        normal = turn * cap + UP * half
        kit.add(name, np.vstack([edge, [[x, height + cap, z]]]), np.tile(normal / np.linalg.norm(normal), (3, 1)),
                [[0, 0], [2 * half / scale, 0], [half / scale, half / scale]], [0, 1, 2])


def wall(name, length, height, thick=0.35, half=POST, scale=2.0, trim=None):
    """A wall along X, from a post to another."""
    a = length / 2 - half
    kit.box(name, (-a, 0, -thick), (a, height, thick), scale=scale, size=0.8, faces="NSU", solid=False)
    if trim:
        kit.box(trim, (-a, height, -thick - 0.06), (a, height + 0.12, thick + 0.06), size=0.8, faces="NSUD", solid=False)
    for s in (-1, 1):
        post(name, s * length / 2, 0, half, height + 0.15, scale=scale)
    kit.solids.append((np.array([-length / 2 - half, 0, -half]), np.array([length / 2 + half, height + 0.3, half])))


def opening(name, length, height, gap, tall, thick=0.35, half=POST, scale=2.0, frame="Wood"):
    """A wall with a way through its middle."""
    a, g = length / 2 - half, gap / 2
    for s in (-1, 1):
        low, high = sorted((s * a, s * g))
        kit.box(name, (low, 0, -thick), (high, height, thick), scale=scale, size=0.8, faces="NSEWU", solid=False)
        post(name, s * length / 2, 0, half, height + 0.15, scale=scale)
        low, high = sorted((s * (length / 2 + half), s * g))
        kit.solids.append((np.array([low, 0, -half]), np.array([high, height + 0.3, half])))
        kit.box(frame, (s * g - 0.1, 0, -thick - 0.08), (s * g + 0.1, tall, thick + 0.08), size=0.8, faces="NSEW", solid=False)
    kit.box(name, (-g, tall, -thick), (g, height, thick), scale=scale, size=0.8, faces="NSUD", solid=False)
    kit.box(frame, (-g - 0.25, tall - 0.05, -thick - 0.09), (g + 0.25, tall + 0.2, thick + 0.09), size=0.8, solid=False)
    kit.solids.append((np.array([-g, tall, -half]), np.array([g, height, half])))


def panel(name, length, height, thick=0.1):
    """The plaster wall of a room. The pictures of the house cover 2 metres."""
    for k in range(round(length / 2)):
        x = -length / 2 + k * 2
        kit.quad(name, (x, 0, thick), (2, 0, 0), (0, height, 0), 0.8, 1, uvs=True)
        kit.quad(name, (x + 2, 0, -thick), (-2, 0, 0), (0, height, 0), 0.8, 1, uvs=True)
    kit.box("Wood", (-length / 2, height, -thick - 0.03), (length / 2, height + 0.12, thick + 0.03), size=0.8, faces="NSU", solid=False)
    for s in (-1, 1):
        post("Wood", s * length / 2, 0, 0.14, height + 0.12, 0.02)
    kit.solids.append((np.array([-length / 2 - 0.14, 0, -0.14]), np.array([length / 2 + 0.14, height, 0.14])))


def flat(name, size=4.0, scale=2.0, y=0.016):
    half = size / 2
    kit.quad(name, (-half, y, half), (size, 0, 0), (0, 0, -size), 0.8, scale)


def path(*lines):
    """Four metres of ground with a dirt path along the lines. Its edges are straight where the next one begins."""
    n = 14
    x, z = np.meshgrid(np.linspace(-2, 2, n + 1), np.linspace(-2, 2, n + 1))
    points = np.stack([x.ravel(), z.ravel()], 1)
    away = np.minimum.reduce([world.distance_to_path(points, line) for line in lines])
    grid = kit.clouds(256, 1)
    i = (points / 9.0 * 256).astype(int) % 256
    inside = np.clip((2 - np.abs(points).max(1)) / 0.8, 0, 1)
    away = away + (grid[i[:, 1], i[:, 0]] - 0.5) * 1.6 * inside
    dirt = np.clip((1.65 - away) / 0.75, 0, 1)
    i = (np.arange(n)[:, None] * (n + 1) + np.arange(n)[None, :]).ravel()
    kit.add("Meadow", np.stack([points[:, 0], np.full(len(points), 0.012), points[:, 1]], 1), np.tile(UP, (len(points), 1)), points / 4.0,
            np.stack([i, i + n + 1, i + 1, i + 1, i + n + 1, i + n + 2], 1).ravel(), dirt)


def mound(radius, depth, height, seed=1):
    """A hill of grass. Returns its surface, to walk on it."""
    rows, sides = 7, 18
    grid = kit.clouds(256, seed)
    angle = np.linspace(0, 2 * np.pi, sides + 1)
    wobble = 1 + 0.16 * np.sin(angle * 3 + seed) + 0.08 * np.sin(angle * 5)
    positions = []
    for k in range(rows + 1):
        r = k / rows
        rise = (np.cos(r * np.pi) + 1) / 2
        bump = grid[(np.sin(angle) * r * 60).astype(int) % 256, (np.cos(angle) * r * 60).astype(int) % 256] - 0.5
        positions.append(np.stack([np.sin(angle) * r * radius * wobble, rise * height * (1 + bump * 0.35 * r) - 0.04 * r,
                                   np.cos(angle) * r * depth * wobble], 1))
    positions = np.concatenate(positions)
    i = (np.arange(rows)[:, None] * (sides + 1) + np.arange(sides)[None, :]).ravel()
    m = sides + 1
    index = np.stack([i, i + m, i + m + 1, i, i + m + 1, i + 1], 1).ravel()
    a, b, c = (positions[index[k::3]] for k in range(3))
    face = np.cross(b - a, c - a)
    normals = np.zeros_like(positions)
    for k in range(3):
        np.add.at(normals, index[k::3], face)
    # The middle, and the first and the last side, are the same place.
    normals[:m] = UP
    both = normals[0::m] + normals[sides::m]
    normals[0::m], normals[sides::m] = both, both
    normals /= np.maximum(np.linalg.norm(normals, axis=1), 1e-9)[:, None]
    kit.add("Meadow", positions, normals, positions[:, [0, 2]] / 4.0, index, np.zeros(len(positions)))
    return positions, index


def pine(tall):
    tube("Bark", (0, -0.3, 0), (0, tall, 0), 0.2 * tall / 5, 0.04, rows=2, scale=1.5)
    tiers = 6
    for k in range(tiers):
        y = tall * (0.24 + 0.72 * k / (tiers - 1))
        reach = tall * 0.31 * (1 - 0.78 * k / (tiers - 1))
        for j in range(6):
            turn = (j + 0.5 * (k % 2)) / 6 * 2 * np.pi + world.rng.uniform(-0.15, 0.15)
            out, side = np.array([np.sin(turn), 0, np.cos(turn)]), np.array([np.cos(turn), 0, -np.sin(turn)])
            top, low = UP * (y + reach * 0.42), UP * (y - reach * 0.4) + out * reach
            width = reach * 0.72
            corners = np.array([low - side * width, low + side * width, top + side * width * 0.4, top - side * width * 0.4])
            normals = np.tile(out * 0.7 + UP * 0.7, (4, 1))
            kit.add("Leaves", corners, normals, [[0, 0.95], [1, 0.95], [0.8, 0.1], [0.2, 0.1]], [0, 1, 2, 0, 2, 3])
    kit.occluders.append((np.array([-0.5, tall * 0.25, -0.5]), np.array([0.5, tall * 0.8, 0.5])))
    solid(0, 0, 0.6, 0.6, 3)


def bush(size):
    middle = UP * 0.32 * size
    for k in range(8):
        turn = k / 8 * np.pi + world.rng.uniform(-0.2, 0.2)
        center = middle + [np.cos(turn * 2) * 0.28 * size, world.rng.uniform(-0.05, 0.12) * size, np.sin(turn * 2) * 0.28 * size]
        right = np.array([np.cos(turn), 0, np.sin(turn)]) * 0.62 * size
        up = UP * 0.48 * size
        corners = np.array([center - right - up, center + right - up, center + right + up, center - right + up])
        normals = corners - middle + UP * 0.6 * size
        normals /= np.linalg.norm(normals, axis=1)[:, None]
        kit.add("Leaves", corners, normals, [[0, 1], [1, 1], [1, 0], [0, 0]], [0, 1, 2, 0, 2, 3])
    solid(0, 0, 0.9 * size, 0.9 * size, 1.0 * size)


def tufts(count, reach, low, high, name="Grass"):
    for k in range(count):
        far, turn = reach * np.sqrt((k + 0.5) / count), k * 2.4
        kit.grass(np.sin(turn) * far, np.cos(turn) * far, world.rng.uniform(low, high))
    if name != "Grass":
        kit.parts[name] = kit.parts.pop("Grass")


def barrel(x=0.0, z=0.0):
    lathe("Wood", [(0.27, 0), (0.34, 0.25), (0.36, 0.45), (0.34, 0.65), (0.27, 0.9)], (x, 0, z), 10)
    lathe("Wood", [(0.27, 0.9), (0.26, 0.86), (0.0, 0.86)], (x, 0, z), 10)
    for y in (0.2, 0.66):
        lathe("Black", [(0.335, y), (0.352, y + 0.03), (0.345, y + 0.07)], (x, 0, z), 10)
    solid(x, z, 0.7, 0.7, 1.0)


def crate(x, z, size, y=0.0):
    half = size / 2
    kit.box("Wood", (x - half, y, z - half), (x + half, y + size, z + half), scale=0.8, size=0.4, faces="NSEWU")
    for s in (-1, 1):
        for t in (-1, 1):
            kit.box("Wood", (x + s * half - 0.05, y, z + t * half - 0.05), (x + s * half + 0.05, y + size + 0.02, z + t * half + 0.05),
                    scale=0.5, size=0.4, faces="NSEWU", solid=False)


def legs(width, depth, height, thick=0.05):
    for s in (-1, 1):
        for t in (-1, 1):
            x, z = s * (width / 2 - thick), t * (depth / 2 - thick)
            kit.box("Wood", (x - thick, 0, z - thick), (x + thick, height, z + thick), size=0.8, faces="NSEW", solid=False)


# --- The pieces -----------------------------------------------------------------------------------


def small_house(): world.house(0, 0, 5.5, 4.8)
def house(): world.house(0, 0, 6.5, 5.2)
def big_house(): world.house(0, 0, 9.0, 6.0, 3.2)


def tower():
    """Round, with a pointed roof."""
    lathe("Stone", [(2.1, 0), (2.0, 0.5), (1.9, 0.6), (1.85, 3), (1.85, 6.2)], sides=14)
    lathe("Trim", [(1.85, 6.2), (2.15, 6.35), (2.15, 6.65), (1.9, 6.65)], sides=14)
    lathe("Roof", [(2.5, 6.45), (1.65, 7.7), (0.8, 9.0), (0.0, 10.3)], sides=14)
    lathe("Wood", [(0.0, 6.5), (2.5, 6.44)], sides=14)
    # The pictures go around it many times, and not once.
    for name, times, scale in (("Stone", 6, 0.5), ("Trim", 6, 1), ("Roof", 6, 0.45), ("Wood", 6, 1)):
        for piece in kit.parts[name]:
            piece[2] *= [times, scale]
    card("Openings", (-0.6, 0.05, 2.06), (1.2, 0, 0), (0, 2.2, 0), (0.5, 0, 1, 1))
    for y, turn in ((3.6, 0.4), (4.6, 2.4), (3.4, 4.4)):
        out, side = np.array([np.sin(turn), 0, np.cos(turn)]), np.array([np.cos(turn), 0, -np.sin(turn)])
        card("Openings", out * 1.9 - side * 0.35 + UP * y, side * 0.7, UP, (0, 0, 0.5, 1))
    solid(0, 0, 3.7, 3.7, 8)
    kit.occluders.append((np.array([-1.3, 0, -1.3]), np.array([1.3, 6, 1.3])))


def market_stall():
    for s in (-1, 1):
        for z, tall in ((-0.7, 2.5), (0.9, 2.1)):
            tube("Wood", (s * 1.4, 0, z), (s * 1.4, tall, z), 0.05, 0.05, 6)
    for k in range(6):
        x = -1.55 + k * 3.1 / 6
        sheet("Canvas" if k % 2 else "Mat", ([x, 2.55, -0.85], [x + 3.1 / 6, 2.55, -0.85], [x + 3.1 / 6, 2.05, 1.15], [x, 2.05, 1.15]))
        sheet("Canvas" if k % 2 else "Mat", ([x, 2.05, 1.15], [x + 3.1 / 6, 2.05, 1.15], [x + 3.1 / 6, 1.82, 1.2], [x, 1.82, 1.2]))
    kit.box("Wood", (-1.45, 0, 0.2), (1.45, 0.85, 0.85), scale=1.4, size=0.5, faces="NSEW")
    kit.box("Wood", (-1.55, 0.85, 0.12), (1.55, 0.93, 0.93), scale=1.4, size=0.5, solid=False)
    crate(-1.0, -0.5, 0.5)


def wooden_gate():
    for s in (-1, 1):
        kit.box("Stone", (s * 2.9 - 0.45, 0, -0.45), (s * 2.9 + 0.45, 3.2, 0.45), scale=1.8, size=0.6, faces="NSEWU")
    kit.box("Wood", (-3.6, 3.2, -0.3), (3.6, 3.5, 0.3), scale=1.4, size=0.6)


def fence(length):
    for s in (-1, 1):
        post("Wood", s * length / 2, 0, 0.08, 1.0, 0.03, 1.0)
    for k in range(1, round(length / 2)):
        post("Wood", -length / 2 + k * 2, 0, 0.08, 1.0, 0.03, 1.0)
    for y in (0.4, 0.75):
        kit.box("Wood", (-length / 2, y, -0.04), (length / 2, y + 0.12, 0.04), scale=1.4, size=0.9, faces="NSUD", solid=False)
    solid(0, 0, length + 0.16, 0.25, 1.4)


def hedge():
    """Two metres. Its ends are leaves too, so it can turn anywhere."""
    for k in range(9):
        x = -1 + k * 0.25
        for lean in (-0.18, 0.18):
            right, up = np.array([0.5, 0, 0.12 * np.sign(lean)]), UP * 0.6 + [0, 0, -lean]
            center = np.array([x + world.rng.uniform(-0.08, 0.08), 0.55 + world.rng.uniform(-0.06, 0.06), lean])
            corners = np.array([center - right - up, center + right - up, center + right + up, center - right + up])
            normals = np.tile([0, 0.8, 0.6 * np.sign(lean)], (4, 1))
            kit.add("Leaves", corners, normals, [[0, 0.95], [1, 0.95], [1, 0.05], [0, 0.05]], [0, 1, 2, 0, 2, 3])
    kit.occluders.append((np.array([-1.1, 0, -0.12]), np.array([1.1, 0.7, 0.12])))
    solid(0, 0, 2.3, 0.6, 1.4)


def low_wall(): wall("Stone", 2, 0.9, 0.2, 0.27, 2.0, "Trim")
def stone_wall(): wall("Stone", 4, 3.6)
def short_stone_wall(): wall("Stone", 2, 3.6)
def stone_doorway(): opening("Stone", 4, 3.6, 2.0, 2.7, frame="Trim")
def room_wall(): panel("House", 4, 3.0)
def short_room_wall(): panel("House", 2, 3.0)


def room_window():
    panel("House", 2, 3.0)
    card("Openings", (-0.5, 1.0, 0.13), (1.0, 0, 0), (0, 1.2, 0), (0, 0, 0.5, 1))
    card("Openings", (0.5, 1.0, -0.13), (-1.0, 0, 0), (0, 1.2, 0), (0, 0, 0.5, 1))


def room_doorway():
    for s in (-1, 1):
        post("Wood", s, 0, 0.14, 3.12, 0.02)
        kit.solids.append((np.array([s - 0.14, 0, -0.14]), np.array([s + 0.14, 3, 0.14])))
    kit.box("Plaster", (-1, 2.3, -0.1), (1, 3.0, 0.1), size=0.8, faces="NS", solid=False)
    kit.box("Wood", (-1, 2.2, -0.13), (1, 2.35, 0.13), size=0.8, solid=False)
    kit.box("Wood", (-1, 3.0, -0.13), (1, 3.12, 0.13), size=0.8, faces="NSU", solid=False)


def tree(): world.tree(0, 0)
def big_tree(): world.tree(0, 0, 0, 1.6)
def tall_pine(): pine(7.0)
def small_pine(): pine(4.2)
def small_bush(): bush(1.0)
def big_bush(): bush(1.6)
def rock(): world.rock(0, 0, 0, 0.7)
def big_rock(): world.rock(0, 0, 0.1, 1.5)
def pebbles():
    for x, z, size in ((0, 0, 0.22), (0.4, 0.2, 0.14), (-0.3, 0.35, 0.17), (0.15, -0.35, 0.11)):
        world.rock(x, z, 0, size, False)
def grass(): tufts(6, 1.1, 0.5, 0.85)
def tall_grass(): tufts(14, 1.1, 1.0, 1.3)
def flowers(): tufts(6, 0.9, 0.45, 0.65, "Flowers")


def stump():
    tube("Bark", (0, -0.1, 0), (0, 0.45, 0), 0.42, 0.32, 9)
    lathe("Wood", [(0.32, 0.45), (0.0, 0.46)], sides=9)
    solid(0, 0, 0.7, 0.7, 0.6)


def fallen_log():
    world.log(0, 0.22, -1.2, 2.4, 0.25, 8)
    # Along X, like the walls.
    for pieces in kit.parts.values():
        for piece in pieces:
            for k in (0, 1):
                piece[k] = piece[k][:, [2, 1, 0]] * [1, 1, -1]
    solid(0, 0, 2.4, 0.5, 0.5)


def hill(): return mound(6.5, 5.0, 3.4, 2)
def low_hill(): return mound(5.0, 4.2, 0.9, 5)


def pond():
    angle = np.linspace(0, 2 * np.pi, 17)
    ring = np.stack([np.sin(angle) * 2.4, np.full(17, 0.05), np.cos(angle) * 1.8], 1)
    kit.add("Water", np.vstack([[[0, 0.05, 0]], ring]), np.tile(UP, (18, 1)), np.vstack([[[0, 0]], ring[:, [0, 2]]]),
            np.stack([np.zeros(16, int), np.arange(1, 17), np.arange(2, 18)], 1).ravel())
    for k in range(17):
        a = k / 17 * 2 * np.pi
        world.rock(np.sin(a) * 2.5, np.cos(a) * 1.9, -0.05, world.rng.uniform(0.26, 0.42), False)
    solid(0, 0, 4.2, 3.4, 1.0)
    solid(0, 0, 5.0, 2.0, 1.0)


def straight_path(): path([(0, -2), (0, 2)])
def path_corner(): path([(0, 2), (0, 0.6), (0.6, 0), (2, 0)])
def path_fork(): path([(-2, 0), (2, 0)], [(0, 0), (0, 2)])
def path_crossing(): path([(-2, 0), (2, 0)], [(0, -2), (0, 2)])
def path_end(): path([(0, 0.2), (0, 2)])
def dirt_square(): path([(x, -4) if k else (x, 4) for x in (-2, -1, 0, 1, 2) for k in (x % 2, 1 - x % 2)])
def stone_floor(): flat("Floor")
def small_stone_floor(): flat("Floor", 2)
def wood_floor(): flat("Wood")
def small_wood_floor(): flat("Wood", 2)
def rug(): flat("Mat", 2.0, 1.0, 0.024)


def platform():
    kit.box("Stone", (-2, 0, -2), (2, 1, 2), size=0.8, faces="NSEW", solid=False)
    kit.quad("Floor", (-2, 1, 2), (4, 0, 0), (0, 0, -4), 0.8, 2.0)
    kit.solids.append((np.array([-2.0, -0.5, -2]), np.array([2.0, 1, 2])))


def stairs():
    """Up to a platform, that is behind."""
    for k in range(5):
        kit.box("Trim", (-2, 0, -2 + 0.0), (2, 0.2 * (k + 1), 2 - 0.8 * k - 0.0), size=0.8, faces="SEWU", solid=False)
    return [[-2, 0, 2.2], [2, 0, 2.2], [2, 1, -1.4], [-2, 1, -1.4], [-2, 1, -2], [2, 1, -2], [-2, 0, -2], [2, 0, -2]], \
        [0, 1, 2, 0, 2, 3, 3, 2, 5, 3, 5, 4, 4, 5, 7, 4, 7, 6, 0, 3, 4, 0, 4, 6, 1, 7, 5, 1, 5, 2]


def pillar(): kit.pillar(0, 0, 4.2)
def broken_pillar(): kit.pillar(0, 0, 2.4, broken=True)


def rubble():
    for x, z, size in ((0, 0, 0.6), (0.62, 0.25, 0.38), (-0.5, 0.42, 0.3), (0.2, -0.6, 0.34)):
        kit.box("Stone", (x - size / 2, 0, z - size / 2), (x + size / 2, size * 0.7, z + size / 2), scale=1.5, size=0.4, faces="NSEWU")


def altar():
    kit.box("Trim", (-0.9, 0, -0.55), (0.9, 0.16, 0.55), size=0.4, faces="NSEWU", solid=False)
    kit.box("Stone", (-0.7, 0.16, -0.38), (0.7, 0.85, 0.38), scale=1.4, size=0.4, faces="NSEW", solid=False)
    kit.box("Trim", (-0.85, 0.85, -0.5), (0.85, 1.0, 0.5), size=0.4, solid=False)
    solid(0, 0, 1.8, 1.1, 1.0)


def throne():
    kit.box("Trim", (-0.7, 0, -0.6), (0.7, 0.55, 0.6), size=0.4, faces="NSEWU")
    kit.box("Trim", (-0.7, 0.55, -0.6), (0.7, 2.5, -0.3), size=0.4, faces="NSEWU")
    for s in (-1, 1):
        kit.box("Trim", (s * 0.6 - 0.12, 0.55, -0.3), (s * 0.6 + 0.12, 0.95, 0.6), size=0.4, faces="NSEWU", solid=False)


def brazier():
    """Only its stand: the scene has the fire."""
    lathe("Trim", [(0.3, 0), (0.28, 0.1), (0.1, 0.16), (0.08, 0.8), (0.12, 0.9), (0.3, 1.05), (0.32, 1.12), (0.26, 1.12), (0.0, 1.02)], sides=10)
    solid(0, 0, 0.55, 0.55, 1.4)


def small_well(): world.well(0, 0)
def one_barrel(): barrel()
def barrels():
    barrel(-0.4, 0)
    barrel(0.38, -0.12)
    barrel(0.05, 0.62)
def one_crate(): crate(0, 0, 0.7)
def crates():
    crate(-0.42, 0, 0.7)
    crate(0.42, -0.08, 0.7)
    crate(-0.05, -0.05, 0.6, 0.72)


def signpost():
    kit.box("Wood", (-0.06, 0, -0.06), (0.06, 1.5, 0.06), size=0.8, faces="NSEWU", solid=False)
    kit.box("Wood", (-0.55, 0.95, 0.06), (0.55, 1.4, 0.12), scale=1.2, size=0.5, solid=False)
    solid(0, 0, 0.5, 0.3, 1.6)


def bench():
    kit.box("Wood", (-0.8, 0.42, -0.2), (0.8, 0.5, 0.2), scale=1.4, size=0.5, solid=False)
    legs(1.5, 0.4, 0.42)
    solid(0, 0, 1.6, 0.4, 0.5)


def table():
    kit.box("Wood", (-0.8, 0.72, -0.5), (0.8, 0.8, 0.5), scale=1.4, size=0.5, solid=False)
    legs(1.5, 0.9, 0.72)
    solid(0, 0, 1.6, 1.0, 0.8)


def stool():
    lathe("Wood", [(0.2, 0.4), (0.21, 0.46), (0.0, 0.47)], sides=9)
    legs(0.36, 0.36, 0.42, 0.03)
    solid(0, 0, 0.4, 0.4, 0.5)


def slot_machine():
    """The pictures of the games are three in a row: a machine, a cloth and a sign."""
    kit.box("Wood", (-0.44, 0, -0.32), (0.44, 0.16, 0.36), scale=1.4, size=0.5, faces="NSEWU", solid=False)
    kit.box("Mat", (-0.4, 0.16, -0.3), (0.4, 1.56, 0.28), scale=1.0, size=0.5, faces="NEWU", solid=False)
    card("Games", (-0.4, 0.16, 0.28), (0.8, 0, 0), (0, 1.4, 0), (0, 0, 1 / 3, 1))
    kit.box("Trim", (-0.45, 1.56, -0.33), (0.45, 1.66, 0.33), scale=1.0, size=0.5, solid=False)
    card("Games", (-0.25, 1.66, 0.05), (0.5, 0, 0), (0, 0.42, 0), (2 / 3, 0, 1, 1))
    card("Games", (0.25, 1.66, 0.0), (-0.5, 0, 0), (0, 0.42, 0), (2 / 3, 0, 1, 1))
    tube("Trim", np.array([0.47, 0.85, 0.0]), np.array([0.47, 1.35, 0.1]), 0.025, 0.02, 6)
    lathe("Mat", [(0.0, -0.06), (0.055, 0.0), (0.0, 0.06)], (0.47, 1.38, 0.1), 7)
    solid(0, 0, 0.9, 0.7, 1.7)


def card_table():
    kit.box("Wood", (-0.85, 0.74, -0.6), (0.85, 0.84, 0.6), scale=1.4, size=0.5, solid=False)
    card("Games", (-0.78, 0.845, 0.53), (1.56, 0, 0), (0, 0, -1.06), (1 / 3, 0, 2 / 3, 1))
    legs(1.5, 1.05, 0.74, 0.06)
    solid(0, 0, 1.7, 1.2, 0.85)


def counter():
    kit.box("Wood", (-1.0, 0, -0.22), (1.0, 0.66, 0.22), scale=1.4, size=0.6, faces="NSEWU", solid=False)
    kit.box("Trim", (-1.05, 0.66, -0.27), (1.05, 0.73, 0.27), scale=1.0, size=0.6, solid=False)
    solid(0, 0, 2.1, 0.54, 0.75)


def token_sign():
    """Hangs on a wall behind it."""
    kit.box("Wood", (-0.42, 0, 0), (0.42, 0.84, 0.06), scale=1.4, size=0.5, solid=False)
    card("Games", (-0.37, 0.05, 0.065), (0.74, 0, 0), (0, 0.74, 0), (2 / 3, 0, 1, 1))


def bed():
    kit.box("Wood", (-0.55, 0.12, -1.0), (0.55, 0.35, 1.0), scale=1.4, size=0.5, solid=False)
    kit.box("Mat", (-0.5, 0.35, -0.95), (0.5, 0.52, 0.95), scale=1.0, size=0.5, faces="NSEWU", solid=False)
    kit.box("Canvas", (-0.38, 0.52, -0.88), (0.38, 0.64, -0.5), scale=1.0, size=0.4, faces="NSEWU", solid=False)
    kit.box("Wood", (-0.55, 0, -1.06), (0.55, 1.0, -0.98), scale=1.4, size=0.5, faces="NSEWU", solid=False)
    kit.box("Wood", (-0.55, 0, 0.98), (0.55, 0.62, 1.06), scale=1.4, size=0.5, faces="NSEWU", solid=False)
    solid(0, 0, 1.1, 2.1, 0.8)


def bookshelf():
    for x in (-0.75, 0.69):
        kit.box("Wood", (x, 0, -0.2), (x + 0.06, 2.0, 0.2), scale=1.4, size=0.8, faces="NSEWU", solid=False)
    kit.box("Wood", (-0.7, 0, -0.2), (0.7, 2.0, -0.16), scale=1.4, size=0.8, faces="NS", solid=False)
    for y in (0.05, 0.65, 1.25, 1.9):
        kit.box("Wood", (-0.7, y, -0.18), (0.7, y + 0.06, 0.18), scale=1.4, size=0.8, faces="SUD", solid=False)
    for y in (0.11, 0.71, 1.31):
        x = -0.66
        while x < 0.58:
            w, h = world.rng.uniform(0.05, 0.1), world.rng.uniform(0.28, 0.44)
            if world.rng.random() < 0.85:
                name = ("Mat", "Roof", "Canvas", "Bark")[world.rng.integers(4)]
                kit.box(name, (x, y, -0.12), (x + w - 0.008, y + h, 0.1), scale=1.0, size=1.0, faces="SEWU", solid=False)
            x += w
    solid(0, 0, 1.5, 0.4, 2.0)


def cart():
    kit.box("Wood", (-0.6, 0.55, -1.0), (0.6, 0.63, 1.0), scale=1.4, size=0.6, solid=False)
    for s in (-1, 1):
        kit.box("Wood", (s * 0.58 - 0.03, 0.63, -1.0), (s * 0.58 + 0.03, 0.98, 1.0), scale=1.4, size=0.6, faces="NSEWU", solid=False)
        kit.box("Wood", (s * 0.45 - 0.035, 0.52, 1.0), (s * 0.45 + 0.035, 0.6, 2.0), scale=1.4, size=0.6, solid=False)
        # A wheel is a flat lathe on its side.
        before = len(kit.parts.get("Bark", []))
        lathe("Bark", [(0.0, 0.03), (0.5, 0.03), (0.52, 0), (0.5, -0.03), (0.0, -0.03)][::-1], sides=12)
        for piece in kit.parts["Bark"][before:]:
            for k in (0, 1):
                piece[k] = piece[k][:, [1, 0, 2]] * [1, -1, 1]
            piece[0] += [s * 0.7, 0.5, -0.1]
    kit.box("Wood", (-0.6, 0.63, -1.0), (0.6, 0.98, -0.94), scale=1.4, size=0.6, faces="NSU", solid=False)
    solid(0, 0, 1.5, 2.1, 1.0)


def firewood():
    for dx, y in ((-0.19, 0.09), (0, 0.09), (0.19, 0.09), (-0.1, 0.25), (0.09, 0.25), (0, 0.41)):
        world.log(dx, y, -0.36, 0.72, 0.09)
    solid(0, 0, 0.6, 0.7, 0.4)


# --- On the water: 0 is its surface ---------------------------------------------------------------


def strip(name, first, second, scale=2.0):
    """A band between two lines with the same number of points. Its front is on the left when going along the first one."""
    first, second = np.array(first, float), np.array(second, float)
    n = len(first)
    along = np.gradient(first, axis=0)
    normals = np.cross(along, second - first)
    normals /= np.linalg.norm(normals, axis=1)[:, None]
    far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(first, axis=0), axis=1))])
    wide = np.linalg.norm(second - first, axis=1)
    i = np.arange(n - 1)
    kit.add(name, np.vstack([first, second]), np.vstack([normals, normals]), np.vstack([np.stack([far, 0 * far], 1), np.stack([far, wide], 1)]) / scale,
            np.stack([i, i + 1, i + n, i + 1, i + n + 1, i + n], 1).ravel())


def band(first, second, solid_parts):
    """The same, to collide with."""
    points, faces = solid_parts
    start, n = len(points), len(first)
    points += [list(map(float, p)) for p in [*first, *second]]
    for i in range(n - 1):
        faces += [start + i, start + i + 1, start + i + n, start + i + 1, start + i + n + 1, start + i + n]


def stone_bridge():
    """Over ten metres. Its ends go into the banks."""
    z = np.linspace(-5, 5, 21)
    deck = 1.25 - 1.55 * (z / 5) ** 2
    under = np.where(np.abs(z) < 3, -0.25 + np.sqrt(np.maximum(9 - z ** 2, 0)) * 0.36, -2.0)
    parts = ([], [])

    def line(x, y):
        return np.stack([np.full(21, x), y, z], 1)

    # Width of the way, of the parapet, and its height.
    a, b, top = 1.45, 1.8, deck + 0.6
    strip("Floor", line(-a, deck), line(a, deck))
    band(line(-a, deck), line(a, deck), parts)
    for s in (-1, 1):
        for name, one, two in (("Stone", line(s * a, deck), line(s * a, top)), ("Trim", line(s * a, top), line(s * b, top)),
                               ("Stone", line(s * b, top), line(s * b, under))):
            pair = (one, two) if s > 0 else (two, one)
            strip(name, *pair)
            band(*pair, parts)
    strip("Stone", line(b, under), line(-b, under))
    for s in (-1, 1):
        kit.box("Stone", (s * 1.62 - 0.26, -2, 4.7), (s * 1.62 + 0.26, 0.75, 5.2), scale=2.0, size=0.6, faces="NSEWU")
        kit.box("Stone", (s * 1.62 - 0.26, -2, -5.2), (s * 1.62 + 0.26, 0.75, -4.7), scale=2.0, size=0.6, faces="NSEWU")
    return parts


def pier():
    for k in range(8):
        kit.box("Wood", (-1, 0.4, -2 + k * 0.5 + 0.02), (1, 0.5, -2 + k * 0.5 + 0.48), scale=1.5, size=1.0, solid=False)
    for x in (-0.86, 0.86):
        kit.box("Wood", (x - 0.07, 0.24, -2), (x + 0.07, 0.4, 2), scale=1.5, size=1.0, solid=False)
        for z in (-1, 1):
            tube("Bark", (x * 1.1, -2.5, z), (x * 1.1, 0.72, z), 0.11, 0.1, 7)
    kit.solids.append((np.array([-1.0, 0.1, -2]), np.array([1.0, 0.5, 2])))


def pier_steps():
    """From a pier, that is behind, to the shore."""
    for k in range(5):
        top = 0.5 - 0.2 * (k + 0.5)
        kit.box("Wood", (-1, top - 0.1, -1 + 0.4 * k), (1, top, -1 + 0.4 * k + 0.38), scale=1.5, size=1.0, solid=False)
    for x in (-0.86, 0.86):
        strip("Wood", *[[[x + s * 0.06, 0.34, -1], [x + s * 0.06, -0.66, 1]] for s in (-1, 1)])
        for s in (-1, 1):
            lines = [[[x + s * 0.06, y, -1], [x + s * 0.06, y - 1, 1]] for y in (0.34, 0.14)]
            strip("Wood", *(lines if s < 0 else lines[::-1]))
    parts = ([], [])
    band([[-1, 0.5, -1], [-1, -0.5, 1]], [[1, 0.5, -1], [1, -0.5, 1]], parts)
    return parts


def boat():
    """Along Z, with a bench."""
    z = np.linspace(-1.6, 1.6, 9)
    wide = 0.72 * (1 - np.abs(z / 1.6) ** 3) + 0.03
    rim = 0.38 + 0.16 * (z / 1.6) ** 2
    keel = -0.1 + 0.12 * (z / 1.6) ** 4

    def line(x, y):
        return np.stack([x, y, z], 1)

    for s in (-1, 1):
        outer, inner = (line(s * wide, rim), line(s * wide * 0.55, keel)), (line(s * wide * 0.86, rim), line(s * wide * 0.5, keel + 0.17))
        edge = (line(s * wide * 0.86, rim), line(s * wide, rim))
        for pair, turned in ((outer, s > 0), (inner, s < 0), (edge, s > 0)):
            strip("Wood", *(pair if turned else pair[::-1]), scale=1.5)
    strip("Wood", line(-wide * 0.5, keel + 0.17), line(wide * 0.5, keel + 0.17), 1.5)
    for at in (-0.7, 0.45):
        kit.box("Wood", (-0.6, 0.18, at - 0.14), (0.6, 0.24, at + 0.14), scale=1.5, size=0.6, solid=False)
    solid(0, 0, 1.2, 2.9, 0.6)


def lily_pads():
    random = np.random.default_rng(8)
    for x, z, r in ((0, 0, 0.42), (0.75, 0.3, 0.3), (-0.6, 0.55, 0.34), (0.15, -0.8, 0.28), (-0.75, -0.35, 0.24)):
        angle = np.linspace(0.25, 2 * np.pi - 0.25, 12) + random.uniform(0, 6)
        ring = np.stack([x + np.sin(angle) * r, np.full(12, 0.035), z + np.cos(angle) * r], 1)
        kit.add("Meadow", np.vstack([[[x, 0.03, z]], ring]), np.tile(UP, (13, 1)), np.vstack([[[x, z]], ring[:, [0, 2]]]),
                np.stack([np.zeros(11, int), np.arange(1, 12), np.arange(2, 13)], 1).ravel(), np.zeros(13))


MESHES = "meshes"
PIECES = {
    "buildings": [small_house, house, big_house, tower, small_well, market_stall, wooden_gate],
    "nature": [tree, big_tree, tall_pine, small_pine, small_bush, big_bush, grass, tall_grass, flowers, rock, big_rock, pebbles, stump,
               fallen_log, hill, low_hill, pond],
    "paths_and_floors": [straight_path, path_corner, path_fork, path_crossing, path_end, dirt_square, stone_floor, small_stone_floor,
                         wood_floor, small_wood_floor, rug, platform, stairs],
    "on_the_water": [stone_bridge, pier, pier_steps, boat, lily_pads],
    "walls_and_fences": [fence, long_fence := lambda: fence(4), hedge, low_wall, stone_wall, short_stone_wall, stone_doorway, room_wall,
                         short_room_wall, room_window, room_doorway],
    "ruins": [pillar, broken_pillar, rubble, altar, throne],
    # Parts of a scene that is in pieces/, and not a piece.
    MESHES: [brazier],
    "things": [one_barrel, barrels, one_crate, crates, signpost, bench, table, stool, bed, bookshelf, cart, firewood, slot_machine, card_table, counter, token_sign],
}
NAMES = {long_fence: "long_fence", small_well: "well", one_barrel: "barrel", one_crate: "crate", small_bush: "bush"}


def write_import(path, materials):
    """Tells Godot to use the materials of the demo. It adds the rest."""
    file = path.with_name(path.name + ".import")
    if file.exists():
        return
    chosen = {"materials": {name: {"use_external/enabled": True, "use_external/fallback_path": f"{MATERIALS}{name}.tres",
                                   "use_external/path": f"{MATERIALS}{name}.tres"} for name in materials}}
    file.write_text('[remap]\n\nimporter="scene"\nimporter_version=1\ntype="PackedScene"\n\n[params]\n\n'
                    "meshes/ensure_tangents=false\nmeshes/generate_lods=false\nanimation/import=false\n"
                    f"_subresources={json.dumps(chosen)}\n")


if __name__ == "__main__":
    make_flowers_texture()
    for group, makers in PIECES.items():
        folder = OUT / "meshes" if group == MESHES else OUT / "pieces" / group
        folder.mkdir(parents=True, exist_ok=True)
        for maker in makers:
            name = NAMES.get(maker, maker.__name__)
            if sys.argv[1:] and name not in sys.argv[1:]:
                continue
            world.rng = kit.rng = np.random.default_rng(3)
            # Always something, below everything.
            kit.occluders.append((np.array([-1.0, -99, -1]), np.array([1.0, -98, 1])))
            surface = maker(2) if maker is fence else maker()
            print(name)
            path_ = folder / f"{name}.glb"
            materials = [part.lower() for part in kit.parts]
            kit.write_glb(path_, [surface] if surface else [])
            write_import(path_, materials)
            kit.clear()
