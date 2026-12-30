#!/usr/bin/env python3
"""Draws the emotes: a speech bubble with a sign, for what a character feels.

    python3 make_emotes.py

The pictures go to resources/dialogue/emotes/, where their file name is the name of the emote. It also draws the
icons of some status, white on black like the others. Needs Pillow.
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[4] / "resources" / "dialogue" / "emotes"
ICONS = Path(__file__).resolve().parents[2] / "status"
SIZE = 96
# Drawn bigger and then reduced, for soft borders.
BIG = 4
INK = (38, 34, 58, 255)
PAPER = (252, 250, 240, 255)
RED = (222, 58, 52, 255)
BLUE = (58, 128, 220, 255)
PINK = (238, 84, 130, 255)
GOLD = (240, 172, 32, 255)
VIOLET = (120, 88, 200, 255)


def p(*points):
    """From a drawing of 96 by 96 to the big one."""
    return [(x * BIG, y * BIG) for x, y in points]


def circle(draw, x, y, radius, color):
    draw.ellipse(p((x - radius, y - radius), (x + radius, y + radius)), fill=color)


def line(draw, points, width, color):
    draw.line(p(*points), fill=color, width=round(width * BIG), joint="curve")
    for x, y in (points[0], points[-1]):
        circle(draw, x, y, width / 2, color)


def arc(draw, x, y, radius, start, end, width, color):
    steps = 24
    line(draw, [(x + radius * math.cos(math.radians(start + (end - start) * i / steps)),
                 y + radius * math.sin(math.radians(start + (end - start) * i / steps))) for i in range(steps + 1)], width, color)


def bubble(draw):
    for grow, color in ((4, INK), (0, PAPER)):
        draw.polygon(p((36 - grow, 66), (48, 86 + grow * 1.6), (60 + grow, 66)), fill=color)
        draw.rounded_rectangle(p((8 - grow, 6 - grow), (88 + grow, 74 + grow)), radius=26 * BIG, fill=color)


def surprise(draw):
    draw.polygon(p((40, 16), (56, 16), (52, 48), (44, 48)), fill=RED)
    circle(draw, 48, 60, 5.5, RED)


def question(draw):
    arc(draw, 48, 29, 12, -200, 60, 8, BLUE)
    line(draw, [(53, 40), (48, 47)], 8, BLUE)
    circle(draw, 48, 61, 5.5, BLUE)


def silence(draw):
    for x in (28, 48, 68):
        circle(draw, x, 42, 6, INK)


def anger(draw):
    for turn in range(4):
        angle = math.radians(90 * turn)
        points = [(5, 21), (6, 11), (11, 6), (21, 5)]
        line(draw, [(48 + x * math.cos(angle) - y * math.sin(angle), 40 + x * math.sin(angle) + y * math.cos(angle)) for x, y in points], 6, RED)


def love(draw):
    points = []
    for i in range(60):
        t = math.tau * i / 60
        points.append((48 + 1.45 * 16 * math.sin(t) ** 3,
                       38 - 1.45 * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))))
    draw.polygon(p(*points), fill=PINK)


def song(draw):
    circle(draw, 36, 55, 8, VIOLET)
    circle(draw, 62, 50, 8, VIOLET)
    line(draw, [(42, 55), (42, 24)], 5, VIOLET)
    line(draw, [(68, 50), (68, 19)], 5, VIOLET)
    line(draw, [(42, 25), (68, 20)], 9, VIOLET)


def worry(draw):
    draw.polygon(p((48, 13), (62, 42), (34, 42)), fill=BLUE)
    circle(draw, 48, 47, 15.5, BLUE)
    arc(draw, 48, 47, 9, 20, 90, 4, PAPER)


def idea(draw):
    circle(draw, 48, 32, 16, GOLD)
    draw.polygon(p((38, 42), (58, 42), (55, 52), (41, 52)), fill=GOLD)
    line(draw, [(42, 57), (54, 57)], 5, INK)
    line(draw, [(45, 64), (51, 64)], 5, INK)
    arc(draw, 48, 32, 9, 200, 260, 4, PAPER)


def sleep(draw):
    for x, y, size, width in ((26, 40, 20, 6), (51, 20, 17, 5), (64, 45, 11, 4)):
        line(draw, [(x, y), (x + size, y), (x, y + size), (x + size, y + size)], width, VIOLET)


def icon_asleep(draw, color):
    for x, y, size, width in ((14, 46, 34, 10), (54, 14, 24, 8), (60, 58, 18, 7)):
        line(draw, [(x, y), (x + size, y), (x, y + size), (x + size, y + size)], width, color)


def icon_confused(draw, color):
    points = []
    for i in range(70):
        angle, radius = i * 0.24, 3 + i * 0.5
        points.append((48 + radius * math.cos(angle), 48 + radius * math.sin(angle)))
    line(draw, points, 7, color)


def icon_paralysed(draw, color):
    draw.polygon(p((56, 8), (22, 54), (44, 54), (36, 88), (74, 38), (51, 38)), fill=color)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for sign in (surprise, question, silence, anger, love, song, worry, idea, sleep):
        image = Image.new("RGBA", (SIZE * BIG, SIZE * BIG), INK[:3] + (0,))
        draw = ImageDraw.Draw(image)
        bubble(draw)
        sign(draw)
        image.resize((SIZE, SIZE), Image.LANCZOS).save(OUT / f"{sign.__name__}.png")
    for icon in (icon_asleep, icon_confused, icon_paralysed):
        image = Image.new("L", (SIZE * BIG, SIZE * BIG), 0)
        icon(ImageDraw.Draw(image), 255)
        image.save(ICONS / f"status-{icon.__name__.removeprefix('icon_')}.png")


if __name__ == "__main__":
    main()
