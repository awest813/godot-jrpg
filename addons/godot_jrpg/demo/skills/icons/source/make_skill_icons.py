#!/usr/bin/env python3
"""Draws the icons of the skills, in the folder above. The shapes come from the script of the things.

    pip install pillow
    python3 make_skill_icons.py
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[3] / "items" / "icons" / "source"))
import make_icons  # noqa: E402
from make_icons import Icon  # noqa: E402

make_icons.OUT = Path(__file__).resolve().parent.parent

STEEL = (206, 216, 232, 255)
EDGE = (150, 164, 192, 255)
WOOD = (150, 98, 56, 255)
GOLD = (244, 200, 84, 255)
ORANGE = (250, 128, 40, 255)
YELLOW = (255, 220, 100, 255)
RED = (222, 62, 62, 255)
GREEN = (92, 200, 104, 255)
WHITE = (244, 248, 255, 255)
BLUE = (96, 160, 250, 255)
VIOLET = (150, 112, 226, 255)
GRAY = (150, 156, 176, 255)


def flame(icon, x, y, size, outer=ORANGE, inner=YELLOW):
    def at(points):
        return [(x + px * size, y + py * size) for px, py in points]
    icon.circle(x, y + 10 * size, 22 * size, outer).polygon(at([(-21, 6), (-14, -14), (-6, -4), (2, -38), (14, -12), (18, -18), (22, 8)]), outer)
    return icon.circle(x, y + 16 * size, 12 * size, inner).polygon(at([(-11, 14), (1, -10), (12, 14)]), inner)


def blade(icon, start, end, width, color=STEEL, grip=WOOD, guard=GOLD):
    """From the grip to the point."""
    (x, y), (u, v) = start, end
    length = math.hypot(u - x, v - y)
    dx, dy = (u - x) / length, (v - y) / length
    def at(along, across):
        return (x + dx * along - dy * across, y + dy * along + dx * across)
    icon.polygon([at(0, -3.5), at(length * 0.28, -3.5), at(length * 0.28, 3.5), at(0, 3.5)], grip)
    icon.polygon([at(length * 0.28, -width), at(length * 0.82, -width), at(length, 0), at(length * 0.82, width), at(length * 0.28, width)], color)
    icon.polygon([at(length * 0.28, 0), at(length, 0), at(length * 0.82, width), at(length * 0.28, width)], EDGE)
    return icon.polygon([at(length * 0.24, -width - 7), at(length * 0.31, -width - 7), at(length * 0.31, width + 7), at(length * 0.24, width + 7)], guard)


def axe(icon, dx=0):
    icon.line([(30 + dx, 84), (56 + dx, 18)], 8, WOOD)
    return icon.polygon([(44 + dx, 22), (62 + dx, 12), (84 + dx, 22), (88 + dx, 44), (72 + dx, 52), (60 + dx, 42), (36 + dx, 44)], STEEL).polygon([(84 + dx, 22), (88 + dx, 44), (72 + dx, 52), (78 + dx, 38)], WHITE)


def shield(icon, main, border, sign, size=1.0):
    def at(points, scale=1.0):
        return [(48 + x * size * scale, 46 + y * size * scale) for x, y in points]
    shape = [(-32, -30), (0, -38), (32, -30), (30, 8), (18, 28), (0, 40), (-18, 28), (-30, 8)]
    return icon.polygon(at(shape), border).polygon(at(shape, 0.78), main).polygon(at([(0, -20), (12, 0), (0, 20), (-12, 0)]), sign)


def cross(icon, color, x=48, y=48, size=1.0):
    return icon.box(x - 9 * size, y - 28 * size, x + 9 * size, y + 28 * size, color, 4).box(x - 28 * size, y - 9 * size, x + 28 * size, y + 9 * size, color, 4)


def rays(icon, x, y, start, end, count, color, first=0.0, turn=math.tau, width=5):
    for i in range(count):
        angle = first + turn * i / (count if turn == math.tau else count - 1)
        icon.line([(x + math.cos(angle) * start, y + math.sin(angle) * start), (x + math.cos(angle) * end, y + math.sin(angle) * end)], width, color)
    return icon


def chevrons(icon, color, side):
    for i in range(3):
        x = 48 + side * (i * 20 - 26)
        icon.line([(x, 24), (x + side * 18, 48), (x, 72)], 11, color)
    return icon


def tree(icon, x, y, size, color):
    icon.box(x - 4 * size, y + 20 * size, x + 4 * size, y + 38 * size, WOOD, 1)
    for i in range(3):
        icon.polygon([(x, y + (-36 + i * 15) * size), (x + (13 + i * 5) * size, y + (-10 + i * 16) * size), (x - (13 + i * 5) * size, y + (-10 + i * 16) * size)], color)
    return icon


def pouch(icon, x, y, size):
    icon.circle(x, y + 8 * size, 24 * size, WOOD).polygon([(x - 13 * size, y - 24 * size), (x + 13 * size, y - 24 * size), (x + 7 * size, y - 10 * size), (x - 7 * size, y - 10 * size)], WOOD)
    return icon.box(x - 11 * size, y - 15 * size, x + 11 * size, y - 9 * size, GOLD, 2).circle(x, y + 9 * size, 9 * size, GOLD)


def wing(icon, light, dark):
    for i, (u, v) in enumerate(((88, 10), (90, 30), (84, 48), (72, 62))):
        icon.polygon([(10, 34 + i * 6), (44, 14 + i * 11), (u, v), (52, 34 + i * 11), (18, 54 + i * 5)], light if i % 2 == 0 else dark)
    return icon


def make():
    flame(Icon(), 48, 50, 1.2).save("fire")
    flame(flame(flame(Icon(), 24, 58, 0.72, RED, ORANGE), 72, 58, 0.72, RED, ORANGE), 48, 48, 0.95).save("blaze")
    rays(Icon(), 48, 64, 32, 44, 7, YELLOW, math.pi, math.pi).circle(48, 64, 26, ORANGE).circle(48, 64, 18, YELLOW).box(8, 66, 88, 92, (92, 74, 120, 255), 3).save("first_morning")
    cross(Icon(), GREEN, size=1.25).save("mend")
    cross(rays(Icon(), 48, 48, 28, 44, 12, YELLOW).circle(48, 48, 30, GOLD), WHITE, size=0.75).save("dawnlight")
    cross(Icon().line([(8, 34), (30, 26), (54, 34), (88, 24)], 6, BLUE).line([(8, 66), (34, 74), (60, 64), (88, 72)], 6, BLUE), GREEN, size=1.0).save("second_wind")
    chevrons(Icon(), YELLOW, 1).save("haste")
    chevrons(Icon(), VIOLET, -1).save("slow")
    wing(Icon().line([(16, 88), (24, 64)], 5, YELLOW).line([(34, 90), (40, 68)], 5, YELLOW), WHITE, BLUE).save("homeward")
    icon = Icon().circle(42, 52, 32, YELLOW)
    # The dark part of the moon is cut out.
    moon = Icon().circle(58, 42, 28, WHITE)
    icon.image.paste((0, 0, 0, 0), (0, 0), moon.image.getchannel("A"))
    icon.line([(56, 20), (74, 20), (56, 40), (74, 40)], 6, WHITE).line([(74, 52), (86, 52), (74, 66), (86, 66)], 5, WHITE).save("lullaby")
    axe(Icon().polygon([(10, 34), (30, 12), (24, 34), (32, 60)], (250, 236, 200, 255))).save("cleave")
    axe(tree(Icon(), 24, 46, 1.0, GREEN), 6).save("timber")
    Icon().polygon([(6, 60), (90, 60), (84, 88), (12, 88)], WOOD).polygon([(40, 60), (56, 60), (50, 72), (56, 80), (44, 88), (46, 74)], (44, 30, 30, 255)).polygon([(16, 54), (24, 26), (36, 52)], GRAY).polygon([(38, 50), (50, 10), (62, 50)], STEEL).polygon([(62, 54), (74, 30), (84, 54)], GRAY).save("earthshaker")
    shield(Icon(), (120, 132, 162, 255), STEEL, RED).polygon([(52, 2), (42, 32), (56, 46), (42, 90), (66, 44), (52, 32), (62, 2)], (30, 24, 40, 255)).save("sunder")
    rays(shield(Icon(), BLUE, STEEL, WHITE, 0.92), 48, 46, 38, 46, 8, YELLOW, math.pi / 8).save("shield_bash")
    shield(Icon(), (54, 92, 190, 255), GOLD, GOLD, 1.12).save("wardens_oath")
    blade(rays(Icon(), 48, 48, 26, 44, 10, YELLOW, width=4), (18, 78), (84, 12), 8, WHITE).save("kept_promise")
    blade(Icon().line([(8, 40), (28, 40)], 5, WHITE).line([(4, 54), (20, 54)], 5, WHITE), (22, 74), (80, 20), 7).save("quick_stab")
    blade(blade(Icon(), (22, 86), (54, 10), 6), (48, 88), (80, 14), 6, STEEL, WOOD, RED).save("twin_fangs")
    icon = Icon()
    for start, end in (((10, 30), (74, 8)), ((14, 54), (88, 26)), ((10, 74), (86, 50)), ((24, 90), (82, 72))):
        (x, y), (u, v) = start, end
        icon.polygon([(x, y), ((x + u) / 2 - 3, (y + v) / 2 - 6), (u, v), ((x + u) / 2 + 3, (y + v) / 2 + 5)], WHITE if y < 60 else RED)
    icon.save("hundred_cuts")
    Icon().polygon([(12, 38), (28, 38), (62, 14), (62, 78), (28, 56), (12, 56)], RED).box(20, 54, 32, 80, GOLD, 3).box(58, 12, 66, 80, GOLD, 3).line([(74, 30), (86, 22)], 5, YELLOW).line([(76, 46), (90, 46)], 5, YELLOW).line([(74, 62), (86, 70)], 5, YELLOW).save("war_cry")
    pouch(Icon(), 48, 52, 1.4).save("steal")
    blade(pouch(Icon(), 34, 58, 1.0), (56, 88), (84, 12), 6).save("mug")
    Icon().circle(30, 56, 20, GRAY).circle(66, 58, 20, GRAY).circle(48, 40, 24, (190, 196, 212, 255)).circle(48, 64, 20, (190, 196, 212, 255)).save("smoke")
    Icon().circle(48, 44, 34, WHITE, 0.62).circle(48, 44, 14, (92, 74, 60, 255)).line([(16, 78), (80, 14)], 7, RED).circle(24, 78, 6, GOLD).circle(42, 84, 5, GOLD).circle(60, 78, 6, GOLD).circle(76, 72, 4, GOLD).save("dust")
    tree(tree(tree(Icon(), 22, 44, 0.95, (54, 136, 84, 255)), 74, 44, 0.95, (54, 136, 84, 255)), 48, 50, 1.15, GREEN).save("whole_forest")

    # What two do together.
    blade(flame(Icon(), 48, 46, 1.35), (20, 84), (80, 10), 8, WHITE).save("dawns_promise")
    axe(shield(Icon(), (54, 92, 190, 255), STEEL, GOLD, 0.95), 8).save("timberfall")
    blade(Icon().box(10, 28, 78, 76, (244, 232, 204, 255), 4).line([(12, 32), (44, 56), (76, 32)], 4, (180, 156, 120, 255)).circle(44, 58, 8, RED), (92, 90), (52, 14), 5).save("special_delivery")


if __name__ == "__main__":
    make()
