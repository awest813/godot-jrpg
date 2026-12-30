#!/usr/bin/env python3
"""Draws the icons of the gifts, the key and the things of a thief, in the folder above.

    pip install pillow
    python3 make_icons.py
"""
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent
SIZE = 96
SCALE = 4
LINE = (24, 20, 32, 255)


class Icon:
    """Shapes in a square of 96, with a dark line around all of them together."""

    def __init__(self):
        self.image = Image.new("RGBA", (SIZE * SCALE, SIZE * SCALE))
        self.draw = ImageDraw.Draw(self.image)

    def polygon(self, points, color):
        self.draw.polygon([(x * SCALE, y * SCALE) for x, y in points], fill=color)
        return self

    def circle(self, x, y, radius, color, tall=1.0):
        self.draw.ellipse([(x - radius) * SCALE, (y - radius * tall) * SCALE, (x + radius) * SCALE, (y + radius * tall) * SCALE], fill=color)
        return self

    def ring(self, x, y, radius, width, color):
        self.draw.ellipse([(x - radius) * SCALE, (y - radius) * SCALE, (x + radius) * SCALE, (y + radius) * SCALE], outline=color, width=width * SCALE)
        return self

    def box(self, left, top, right, bottom, color, corner=3):
        self.draw.rounded_rectangle([left * SCALE, top * SCALE, right * SCALE, bottom * SCALE], corner * SCALE, fill=color)
        return self

    def line(self, points, width, color):
        self.draw.line([(x * SCALE, y * SCALE) for x, y in points], fill=color, width=width * SCALE, joint="curve")
        return self

    def turn(self, degrees):
        self.image = self.image.rotate(degrees, Image.BICUBIC)
        self.draw = ImageDraw.Draw(self.image)
        return self

    def save(self, name):
        alpha = self.image.getchannel("A")
        edge = alpha
        for _ in range(4):
            edge = edge.filter(ImageFilter.MaxFilter(5))
        outline = Image.new("RGBA", self.image.size, LINE)
        outline.putalpha(ImageChops.lighter(edge, alpha))
        Image.alpha_composite(outline, self.image).resize((SIZE, SIZE), Image.LANCZOS).save(OUT / f"{name}.png")


def key():
    gold, dark = (214, 170, 78, 255), (160, 116, 48, 255)
    icon = Icon().ring(48, 24, 15, 7, gold).box(44, 37, 52, 82, gold, 1).box(48, 37, 52, 82, dark, 1)
    icon.box(52, 62, 64, 69, gold, 1).box(52, 73, 61, 80, gold, 1).turn(-38).save("crypt_key")


def gloves():
    skin, dark, cuff = (88, 74, 104, 255), (64, 53, 80, 255), (206, 164, 92, 255)
    icon = Icon()
    for x, top in ((30, 26), (40, 17), (50, 16), (60, 23)):
        icon.box(x, top, x + 9, 54, skin, 4)
    icon.polygon([(68, 48), (76, 38), (82, 43), (70, 64)], skin).box(30, 40, 69, 70, skin, 6).box(54, 44, 69, 70, dark, 6)
    icon.box(33, 68, 67, 82, cuff, 3).turn(12).save("light_gloves")


def signet():
    silver, dark = (190, 198, 214, 255), (132, 142, 164, 255)
    icon = Icon().ring(48, 58, 25, 8, silver).polygon([(34, 26), (62, 26), (69, 38), (48, 50), (27, 38)], dark)
    icon.polygon([(38, 14), (58, 14), (66, 26), (48, 42), (30, 26)], (98, 190, 226, 255)).polygon([(48, 14), (58, 14), (66, 26), (48, 42)], (58, 140, 196, 255))
    icon.polygon([(38, 14), (48, 14), (42, 26), (30, 26)], (190, 236, 250, 255)).save("cold_signet")


def flowers():
    green, light = (62, 128, 66, 255), (104, 170, 84, 255)
    icon = Icon()
    for x in (28, 48, 68):
        icon.line([(x, 34), (48, 62)], 4, green)
    icon.polygon([(30, 54), (66, 54), (54, 86), (42, 86)], (236, 226, 204, 255)).polygon([(48, 54), (66, 54), (54, 86), (48, 86)], (206, 190, 160, 255))
    icon.box(39, 64, 57, 70, (200, 70, 84, 255), 2).circle(38, 52, 6, light).circle(58, 52, 6, light)
    for x, y, color in ((27, 32, (240, 132, 156, 255)), (69, 32, (250, 206, 92, 255)), (48, 22, (150, 150, 238, 255))):
        for dx, dy in ((0, -8), (8, -2), (5, 7), (-5, 7), (-8, -2)):
            icon.circle(x + dx, y + dy, 6.5, color)
        icon.circle(x, y, 5, (255, 244, 208, 255))
    icon.save("wildflowers")


def cake():
    crust, side, honey = (226, 172, 98, 255), (186, 124, 62, 255), (250, 196, 66, 255)
    icon = Icon().polygon([(14, 50), (62, 24), (84, 46), (84, 68), (14, 72)], side).polygon([(14, 50), (62, 24), (84, 46)], crust)
    icon.box(14, 57, 84, 63, (250, 234, 196, 255), 0).polygon([(20, 48), (61, 27), (80, 46)], honey)
    for x, end in ((28, 60), (46, 66), (66, 58)):
        icon.box(x, 44, x + 7, end, honey, 3)
    icon.circle(58, 30, 7, (196, 52, 62, 255)).circle(56, 28, 2, (250, 190, 190, 255)).save("honey_cake")


def book():
    cover, dark, gold = (72, 104, 158, 255), (48, 72, 120, 255), (230, 190, 96, 255)
    icon = Icon().box(24, 14, 74, 82, dark, 5).box(30, 18, 77, 78, (240, 232, 210, 255), 2).box(22, 12, 70, 76, cover, 5).box(22, 12, 31, 76, dark, 4)
    icon.line([(46, 56), (46, 32), (60, 28), (60, 52)], 4, gold).circle(42, 56, 5.5, gold, 0.8).circle(56, 52, 5.5, gold, 0.8).turn(-8).save("songbook")


def stone():
    icon = Icon().polygon([(12, 52), (30, 36), (86, 40), (84, 62), (66, 72), (14, 66)], (118, 128, 146, 255))
    icon.polygon([(12, 52), (30, 36), (86, 40), (68, 55)], (164, 174, 190, 255)).polygon([(34, 40), (60, 42), (50, 50), (26, 49)], (198, 206, 218, 255))
    icon.turn(14).save("whetstone")


if __name__ == "__main__":
    for make in (key, gloves, signet, flowers, cake, book, stone):
        make()
