#!/usr/bin/env python3
"""Draws the icons of the statuses, in the folder above: a white sign on the colour of what it does.

    pip install pillow
    python3 make_status_icons.py
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent
SIZE = 64
SCALE = 6
WHITE = (255, 255, 255, 255)


class Badge:
    def __init__(self, color):
        self.color = (*color, 255)
        self.image = Image.new("RGBA", (SIZE * SCALE, SIZE * SCALE))
        self.draw = ImageDraw.Draw(self.image)
        self.box(1, 1, 63, 63, (16, 18, 34, 255), 14).box(4, 4, 60, 60, self.color, 11)

    def box(self, left, top, right, bottom, color=WHITE, corner=2):
        self.draw.rounded_rectangle([left * SCALE, top * SCALE, right * SCALE, bottom * SCALE], corner * SCALE, fill=color)
        return self

    def shape(self, points, color=WHITE):
        self.draw.polygon([(x * SCALE, y * SCALE) for x, y in points], fill=color)
        return self

    def dot(self, x, y, radius, color=WHITE):
        self.draw.ellipse([(x - radius) * SCALE, (y - radius) * SCALE, (x + radius) * SCALE, (y + radius) * SCALE], fill=color)
        return self

    def line(self, points, width=6, color=WHITE):
        self.draw.line([(x * SCALE, y * SCALE) for x, y in points], fill=color, width=int(width * SCALE), joint="curve")
        for x, y in points:
            self.dot(x, y, width / 2, color)
        return self

    def save(self, name):
        self.image.resize((SIZE, SIZE), Image.LANCZOS).save(OUT / f"{name}.png")


Badge((92, 96, 190)).line([(13, 28), (33, 28), (13, 50), (33, 50)], 6).line([(38, 14), (51, 14), (38, 30), (51, 30)], 5).save("asleep")
Badge((226, 96, 34)).dot(32, 40, 14).shape([(18, 40), (22, 22), (28, 30), (34, 8), (42, 24), (45, 20), (46, 41)]).dot(32, 44, 7, (255, 200, 90, 255)).save("burning")
Badge((196, 88, 176)).line([(32 + (2 + a * 0.024) * math.cos(math.radians(a)), 32 + (2 + a * 0.024) * math.sin(math.radians(a))) for a in range(0, 830, 12)], 5).save("confused")
skull = Badge((70, 70, 84))
skull.dot(32, 27, 17).box(23, 38, 41, 52).dot(25, 29, 5, skull.color).dot(39, 29, 5, skull.color).shape([(32, 34), (35, 40), (29, 40)], skull.color).box(28, 46, 30, 52, skull.color, 0).box(34, 46, 36, 52, skull.color, 0).save("dead")
Badge((58, 112, 206)).shape([(14, 15), (32, 10), (50, 15), (48, 36), (42, 46), (32, 54), (22, 46), (16, 36)]).shape([(32, 16), (44, 19), (43, 34), (39, 42), (32, 47)], (170, 200, 245, 255)).save("defend")
Badge((224, 164, 30)).line([(16, 18), (29, 32), (16, 46)], 7).line([(34, 18), (47, 32), (34, 46)], 7).save("haste")
Badge((206, 176, 24)).shape([(38, 8), (16, 36), (30, 36), (25, 56), (48, 27), (34, 27)]).save("paralysed")
Badge((112, 62, 168)).dot(32, 39, 14).shape([(19, 34), (32, 10), (45, 34)]).dot(27, 41, 4, (178, 130, 226, 255)).save("poisoned")
Badge((104, 112, 140)).line([(48, 18), (35, 32), (48, 46)], 7).line([(30, 18), (17, 32), (30, 46)], 7).save("slow")
