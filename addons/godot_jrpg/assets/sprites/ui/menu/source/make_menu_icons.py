#!/usr/bin/env python3
"""Draws the small icons of the main menu, in the folder above.

    pip install pillow
    python3 make_menu_icons.py
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent
SIZE = 32
SCALE = 8
INK = (236, 242, 255, 255)
SOFT = (150, 172, 226, 255)
GOLD = (255, 219, 115, 255)
NONE = (0, 0, 0, 0)


class Icon:
    def __init__(self):
        self.image = Image.new("RGBA", (SIZE * SCALE, SIZE * SCALE))
        self.draw = ImageDraw.Draw(self.image)

    def shape(self, points, color=INK):
        self.draw.polygon([(x * SCALE, y * SCALE) for x, y in points], fill=color)
        return self

    def dot(self, x, y, radius, color=INK, tall=1.0):
        self.draw.ellipse([(x - radius) * SCALE, (y - radius * tall) * SCALE, (x + radius) * SCALE, (y + radius * tall) * SCALE], fill=color)
        return self

    def box(self, left, top, right, bottom, color=INK, corner=2):
        self.draw.rounded_rectangle([left * SCALE, top * SCALE, right * SCALE, bottom * SCALE], corner * SCALE, fill=color)
        return self

    def line(self, points, width=3, color=INK):
        self.draw.line([(x * SCALE, y * SCALE) for x, y in points], fill=color, width=int(width * SCALE), joint="curve")
        return self

    def save(self, name):
        self.image.resize((SIZE, SIZE), Image.LANCZOS).save(OUT / f"{name}.png")


def ring(count, radius, start=0.0, x=16, y=16):
    return [(x + radius * math.sin(start + math.tau * i / count), y - radius * math.cos(start + math.tau * i / count)) for i in range(count)]


def star(outer, inner, points=4):
    return [(16 + (outer if i % 2 == 0 else inner) * math.sin(math.pi * i / points), 16 - (outer if i % 2 == 0 else inner) * math.cos(math.pi * i / points)) for i in range(points * 2)]


def person(icon, x, y, size, color=INK):
    icon.dot(x, y, 4.6 * size, color).box(x - 7 * size, y + 6 * size, x + 7 * size, y + 17 * size, color, 5 * size)
    return icon


Icon().line([(12, 9), (12, 5), (20, 5), (20, 9)], 2.4, SOFT).box(5, 9, 27, 28, INK, 6).box(10, 17, 22, 24, SOFT, 2).save("items")
Icon().shape(star(14, 4)).dot(26, 7, 2.4, GOLD).dot(6, 25, 2, GOLD).save("skills")
Icon().shape([(26, 3), (29, 6), (14, 22), (10, 18)]).line([(6, 16), (16, 26)], 3.4, GOLD).line([(11, 21), (5, 27)], 3.6, SOFT).save("equip")
Icon().shape([(16, 3), (22, 20), (10, 20)], INK).dot(16, 22, 13, INK, 0.4).box(10.5, 16, 21.5, 19.5, GOLD, 0).save("class")
Icon().shape(ring(6, 14)).shape(ring(6, 9.6), SOFT).shape(ring(6, 5), GOLD).save("panels")
person(Icon(), 16, 9, 1.15).save("status")
person(person(Icon(), 22, 9, 0.9, SOFT), 11, 12, 0.95).save("party")
Icon().line([(8, 3), (8, 29)], 3, SOFT).shape([(9.5, 5), (27, 5), (22, 11.5), (27, 18), (9.5, 18)]).save("orders")
Icon().box(7, 4, 25, 28, INK, 2).line([(11, 10), (21, 10)], 2, SOFT).line([(11, 15), (21, 15)], 2, SOFT).line([(11, 20), (17, 20)], 2, SOFT).dot(22, 25, 4.4, GOLD).save("quests")
Icon().shape([(3, 7), (15, 10), (15, 28), (3, 24)]).shape([(29, 7), (17, 10), (17, 28), (29, 24)]).shape([(21, 6), (25.5, 5), (25.5, 15), (23.2, 12.6), (21, 16)], GOLD).save("books")
Icon().dot(10.5, 12, 7, (255, 150, 170, 255)).dot(21.5, 12, 7, (255, 150, 170, 255)).shape([(4.2, 15), (27.8, 15), (16, 28.5)], (255, 150, 170, 255)).save("bonds")
Icon().shape([(3, 7), (11, 4), (11, 25), (3, 28)]).shape([(11, 4), (21, 8), (21, 29), (11, 25)], SOFT).shape([(21, 8), (29, 5), (29, 26), (21, 29)]).dot(17, 15, 3, GOLD).save("map")
Icon().shape([(27, 3), (29, 12), (17, 23), (10, 24), (12, 16)]).line([(25, 7), (6, 28)], 1.8, SOFT).line([(5, 28.5), (17, 28.5)], 2, GOLD).save("save")
gear = Icon()
for tooth in ring(8, 11.5):
    gear.line([(16, 16), tooth], 5.4)
gear.dot(16, 16, 9.6).dot(16, 16, 4.2, SOFT).save("settings")
Icon().box(5, 3, 20, 29, INK, 1.5).box(8, 6, 17, 29, SOFT, 0).line([(14, 16.5), (25, 16.5)], 3, GOLD).shape([(23, 11), (30, 16.5), (23, 22)], GOLD).save("quit")
Icon().dot(16, 16, 13, GOLD).dot(16, 16, 9.6, (206, 150, 50, 255)).box(14, 9, 18, 23, (255, 236, 170, 255), 1).save("money")
# Only for the battles.
Icon().shape([(4, 5), (16, 2), (28, 5), (27, 18), (22, 25), (16, 30), (10, 25), (5, 18)], SOFT).shape([(7, 7.5), (16, 5), (25, 7.5), (24, 17), (20, 23), (16, 26.5), (12, 23), (8, 17)]).shape([(16, 5), (25, 7.5), (24, 17), (20, 23), (16, 26.5)], GOLD).save("defend")
Icon().dot(16, 21, 9, GOLD).shape([(7.3, 19), (10, 10), (13, 14), (17, 2), (22, 12), (24.7, 19)], GOLD).dot(16, 23, 5).shape([(11.5, 22), (16, 12), (20.5, 22)]).save("focus")
