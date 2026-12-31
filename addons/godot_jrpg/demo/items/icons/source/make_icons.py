#!/usr/bin/env python3
"""Draws the icons of the gifts, the fish, the meals, the key and the things of a thief, in the folder above.

    pip install pillow
    python3 make_icons.py
"""
import math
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


def fish(name, body, belly, back, long=30, tall=13, spots=None, crown=False):
    icon = Icon().polygon([(48 + long - 6, 48), (48 + long + 13, 32), (48 + long + 8, 48), (48 + long + 13, 64)], back)
    icon.polygon([(36, 48 - tall + 3), (52, 48 - tall - 11), (62, 48 - tall + 6)], back).polygon([(44, 48 + tall - 3), (54, 48 + tall + 8), (60, 48 + tall - 5)], back)
    for i in range(41):
        x = i / 40
        high = tall * (math.sin(math.pi * min(x * 1.12, 1) ** 0.7) if x < 0.9 else 0.35)
        left = 48 - long + x * long * 2
        icon.box(left, 48 - high, left + 2.4, 48 + high, body, 1).box(left, 48 + high * 0.25, left + 2.4, 48 + high, belly, 1).box(left, 48 - high, left + 2.4, 48 - high * 0.55, back, 1)
    for x, y in spots or []:
        icon.circle(x, y, 2.6, back)
    icon.circle(48 - long + 13, 45, 4, (250, 250, 240, 255)).circle(48 - long + 12.4, 45, 2, LINE)
    if crown:
        icon.polygon([(22, 34), (20, 20), (28, 27), (33, 17), (38, 27), (46, 20), (44, 34)], (240, 196, 80, 255))
    icon.turn(20).save(name)


def fishes():
    fish("minnow", (176, 200, 214, 255), (226, 236, 240, 255), (112, 146, 172, 255), 22, 8)
    fish("silver_trout", (164, 178, 172, 255), (240, 214, 200, 255), (98, 124, 112, 255), 31, 12, [(40, 41), (50, 43), (58, 40), (66, 44)])
    fish("moon_carp", (150, 164, 232, 255), (220, 226, 255, 255), (92, 98, 184, 255), 28, 16, [(44, 46), (54, 50), (62, 45)])
    fish("old_king", (170, 118, 70, 255), (232, 200, 140, 255), (108, 68, 48, 255), 33, 17, [(44, 44), (52, 49), (60, 43), (68, 47)], True)


def boot():
    skin, dark = (126, 90, 62, 255), (84, 58, 44, 255)
    icon = Icon().box(30, 16, 54, 70, skin, 5).polygon([(30, 50), (54, 50), (80, 62), (82, 76), (30, 76)], skin).box(28, 74, 84, 82, dark, 3).box(27, 13, 57, 24, dark, 3)
    icon.line([(40, 34), (54, 38)], 3, (222, 206, 170, 255)).line([(40, 44), (56, 48)], 3, (222, 206, 170, 255)).polygon([(58, 56), (72, 60), (66, 68)], LINE).save("old_boot")


def rod():
    icon = Icon().line([(16, 82), (78, 14)], 5, (150, 98, 54, 255)).line([(16, 82), (34, 62)], 9, (70, 60, 84, 255)).circle(38, 64, 8, (170, 180, 196, 255)).circle(38, 64, 3, (90, 98, 118, 255))
    icon.line([(78, 14), (80, 58)], 2, (230, 234, 244, 255)).circle(80, 62, 6, (220, 66, 58, 255)).save("fishing_rod")


def grilled():
    icon = Icon().line([(10, 78), (86, 20)], 4, (190, 140, 84, 255))
    body, dark = (206, 138, 70, 255), (120, 66, 36, 255)
    icon.polygon([(22, 60), (36, 42), (58, 32), (70, 34), (62, 50), (42, 64)], body).polygon([(66, 38), (74, 18), (82, 36)], dark)
    for x in (36, 46, 56):
        icon.line([(x - 4, 44), (x + 4, 58)], 3, dark)
    icon.circle(30, 54, 2.5, LINE).save("grilled_fish")


def soup():
    icon = Icon().polygon([(12, 46), (84, 46), (74, 72), (62, 80), (34, 80), (22, 72)], (92, 116, 168, 255)).polygon([(48, 46), (84, 46), (74, 72), (62, 80), (48, 80)], (70, 90, 140, 255))
    icon.circle(48, 46, 36, (232, 190, 110, 255), 0.3).polygon([(34, 46), (48, 30), (54, 44)], (150, 170, 180, 255)).circle(64, 45, 5, (90, 160, 80, 255), 0.6).circle(38, 50, 4, (220, 110, 60, 255), 0.6)
    for x in (36, 50, 64):
        icon.line([(x, 26), (x + 4, 20), (x, 14), (x + 4, 8)], 3, (240, 240, 250, 180))
    icon.save("fisher_soup")


def pie():
    icon = Icon().polygon([(14, 54), (82, 54), (72, 76), (24, 76)], (150, 158, 180, 255)).circle(48, 52, 36, (226, 170, 92, 255), 0.5).circle(48, 50, 29, (244, 202, 126, 255), 0.42)
    icon.circle(48, 48, 12, (250, 240, 190, 255), 0.6).circle(54, 46, 10, (244, 202, 126, 255), 0.6).save("moonlit_pie")


def star_shell():
    icon = Icon()
    points = [(48 + (34 if i % 2 == 0 else 15) * math.sin(math.pi * i / 5), 52 - (34 if i % 2 == 0 else 15) * math.cos(math.pi * i / 5)) for i in range(10)]
    icon.polygon(points, (250, 206, 160, 255)).circle(48, 52, 8, (255, 236, 210, 255))
    for i in range(5):
        angle = math.tau * i / 5
        icon.circle(48 + 17 * math.sin(angle), 52 - 17 * math.cos(angle), 3, (226, 140, 120, 255))
    icon.save("star_shell")


def acorn():
    icon = Icon().circle(48, 56, 20, (186, 122, 60, 255), 1.3).circle(42, 54, 6, (222, 166, 96, 255), 1.8).box(24, 30, 72, 48, (110, 78, 50, 255), 9).box(45, 14, 51, 32, (110, 78, 50, 255), 2)
    icon.polygon([(51, 22), (66, 10), (76, 18), (62, 26)], (96, 160, 80, 255)).save("first_acorn")


def letter():
    icon = Icon().box(14, 28, 82, 74, (240, 228, 200, 255), 3).polygon([(14, 30), (82, 30), (48, 56)], (222, 204, 168, 255)).circle(48, 54, 10, (196, 56, 70, 255)).circle(48, 54, 5, (150, 36, 54, 255))
    icon.turn(-10).save("thirteenth_letter")


def tonic():
    icon = Icon().box(40, 10, 56, 20, (150, 104, 66, 255), 3).box(41, 18, 55, 42, (206, 226, 240, 255), 3).circle(48, 60, 27, (206, 226, 240, 255))
    icon.circle(48, 62, 22, (226, 74, 92, 255)).polygon([(27, 56), (69, 56), (62, 44), (34, 44)], (206, 226, 240, 255)).circle(39, 66, 5, (255, 170, 176, 255)).save("tonic")


def fire_flask():
    icon = Icon().circle(46, 60, 26, (70, 64, 84, 255)).circle(37, 51, 6, (128, 120, 150, 255)).box(38, 28, 54, 40, (110, 102, 130, 255), 3).line([(46, 30), (52, 18), (64, 16)], 4, (214, 190, 140, 255))
    icon.polygon([(64, 4), (76, 16), (72, 28), (58, 26), (56, 14)], (255, 142, 40, 255)).circle(66, 19, 5, (255, 226, 110, 255)).polygon([(46, 48), (58, 64), (46, 76), (34, 64)], (255, 142, 40, 255)).save("fire_flask")


def stew():
    icon = Icon().circle(48, 58, 32, (92, 96, 116, 255), 0.85).box(12, 40, 84, 52, (120, 126, 148, 255), 5).circle(48, 43, 29, (176, 104, 52, 255), 0.32)
    icon.circle(38, 42, 5, (240, 150, 60, 255), 0.7).circle(54, 45, 5, (150, 190, 90, 255), 0.7).circle(62, 41, 4, (240, 214, 150, 255), 0.7)
    icon.line([(36, 28), (32, 20), (38, 12)], 4, (220, 226, 240, 255)).line([(56, 28), (52, 20), (58, 12)], 4, (220, 226, 240, 255)).save("camp_stew")


def body_armor(name, main, light, dark, metal):
    icon = Icon().polygon([(30, 14), (40, 20), (56, 20), (66, 14), (84, 28), (76, 44), (68, 40), (70, 82), (26, 82), (28, 40), (20, 44), (12, 28)], main)
    icon.polygon([(40, 20), (56, 20), (48, 32)], dark).polygon([(30, 14), (12, 28), (20, 44), (28, 40)], light).polygon([(66, 14), (84, 28), (76, 44), (68, 40)], light)
    icon.box(26, 58, 70, 66, dark, 1).box(43, 56, 53, 68, metal, 2)
    if name == "warden_mail":
        icon.polygon([(48, 34), (58, 40), (55, 52), (48, 57), (41, 52), (38, 40)], metal)
    else:
        icon.line([(48, 34), (48, 56)], 3, dark).line([(43, 40), (53, 44)], 2, metal).line([(43, 48), (53, 52)], 2, metal)
    icon.save(name)


def armors():
    body_armor("leather_armor", (164, 108, 62, 255), (190, 134, 82, 255), (112, 70, 40, 255), (232, 206, 130, 255))
    body_armor("warden_mail", (132, 146, 176, 255), (170, 184, 210, 255), (88, 98, 128, 255), (232, 196, 96, 255))


def boots():
    icon = Icon()
    for x, color in ((0, (58, 126, 104, 255)), (22, (78, 158, 130, 255))):
        icon.polygon([(20 + x, 20), (42 + x, 20), (42 + x, 54), (62 + x, 64), (62 + x, 76), (20 + x, 76)], color).box(17 + x, 17, 45 + x, 28, (232, 214, 170, 255), 4).box(19 + x, 73, 64 + x, 80, (96, 70, 50, 255), 2)
    icon.polygon([(40, 40), (18, 30), (4, 34), (18, 40), (8, 46), (22, 48), (16, 56), (40, 54)], (240, 244, 255, 255)).save("swift_boots")


def belt():
    leather, gold, dark = (128, 62, 48, 255), (250, 206, 92, 255), (176, 118, 34, 255)
    icon = Icon().polygon([(6, 36), (48, 44), (90, 36), (90, 60), (48, 70), (6, 60)], leather)
    icon.polygon([(10, 41), (48, 49), (86, 41), (86, 46), (48, 54), (10, 46)], (166, 88, 66, 255))
    icon.circle(48, 54, 24, dark).circle(48, 54, 19, gold).circle(48, 54, 9, (208, 52, 60, 255)).circle(18, 49, 6, gold).circle(78, 49, 6, gold).save("winners_belt")


def bell():
    gold, light, dark = (238, 186, 70, 255), (255, 222, 130, 255), (150, 104, 40, 255)
    icon = Icon().circle(48, 18, 10, dark).circle(48, 18, 5, (40, 34, 50, 255)).circle(48, 80, 9, (240, 234, 214, 255))
    icon.polygon([(48, 22), (62, 28), (70, 46), (74, 64), (84, 74), (12, 74), (22, 64), (26, 46), (34, 28)], gold)
    icon.polygon([(40, 28), (36, 46), (32, 66), (24, 70), (28, 62), (32, 46)], light)
    icon.polygon([(14, 70), (82, 70), (84, 76), (12, 76)], dark).save("tamers_bell")


def die():
    white, side, dot = (246, 240, 224, 255), (206, 196, 180, 255), (196, 44, 62, 255)
    icon = Icon().polygon([(48, 10), (84, 28), (48, 46), (12, 28)], (255, 252, 242, 255)).polygon([(12, 28), (48, 46), (48, 88), (12, 68)], white).polygon([(84, 28), (48, 46), (48, 88), (84, 68)], side)
    for x, y in ((31, 27), (48, 19), (48, 36), (65, 28), (40, 23), (57, 32)):
        icon.circle(x, y, 4, dot, 0.6)
    icon.circle(30, 57, 5, dot).circle(58, 58, 4, dot).circle(74, 53, 4, dot).circle(66, 63, 4, dot).save("loaded_die")


def feather():
    icon = Icon().polygon([(20, 82), (24, 52), (44, 26), (78, 8), (74, 40), (54, 64), (28, 78)], (70, 122, 206, 255)).polygon([(20, 82), (78, 8), (74, 40), (54, 64), (28, 78)], (112, 170, 240, 255))
    icon.line([(12, 90), (72, 16)], 4, (240, 246, 255, 255)).polygon([(66, 38), (74, 40), (54, 64), (50, 54)], (244, 200, 84, 255)).save("swallow_feather")


if __name__ == "__main__":
    for make in (belt, bell, die, feather, key, gloves, signet, flowers, cake, book, stone, fishes, boot, rod, grilled, soup, pie, star_shell, acorn, letter, tonic, fire_flask, stew, armors, boots):
        make()
