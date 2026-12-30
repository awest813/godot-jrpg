#!/usr/bin/env python3
"""Draws the symbols of the slot machines, in the folder above, and the picture of the games for the 3D pieces, in
demo/world/textures. The shapes come from the script of the things.

    pip install pillow
    python3 make_game_icons.py
"""
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

DEMO = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(DEMO / "items" / "icons" / "source"))
import make_icons  # noqa: E402
from make_icons import Icon  # noqa: E402

OUT = Path(__file__).resolve().parent.parent

GOLD, LIGHT, DARK = (244, 196, 76, 255), (255, 232, 150, 255), (184, 124, 40, 255)
GREEN = (84, 168, 84, 255)


def symbols():
    make_icons.OUT = OUT
    icon = Icon().circle(48, 58, 22, (196, 128, 62, 255), 1.2).circle(40, 56, 6, (232, 178, 110, 255), 1.9)
    icon.box(20, 28, 76, 48, (118, 80, 48, 255), 10).box(44, 10, 52, 30, (118, 80, 48, 255), 2).polygon([(51, 20), (68, 8), (80, 16), (64, 26)], GREEN).save("acorn")
    icon = Icon().line([(34, 60), (46, 24), (62, 14)], 5, (92, 62, 40, 255)).line([(64, 62), (56, 34), (48, 22)], 5, (92, 62, 40, 255))
    icon.polygon([(52, 20), (66, 6), (86, 12), (72, 26)], GREEN)
    for x, y in ((32, 66), (66, 68)):
        icon.circle(x, y, 19, (212, 44, 62, 255)).circle(x - 6, y - 7, 5, (255, 168, 172, 255))
    icon.save("berries")
    icon = Icon().circle(48, 14, 7, DARK).polygon([(36, 22), (60, 22), (68, 40), (72, 62), (84, 74), (12, 74), (24, 62), (28, 40)], GOLD).polygon([(40, 26), (48, 26), (40, 66), (28, 68), (33, 42)], LIGHT)
    icon.box(10, 70, 86, 78, DARK, 4).circle(48, 82, 8, DARK).save("bell")
    icon = Icon().polygon([(14, 26), (32, 48), (48, 14), (64, 48), (82, 26), (76, 72), (20, 72)], GOLD).box(18, 70, 78, 82, DARK, 3)
    icon.circle(14, 24, 6, LIGHT).circle(48, 12, 7, LIGHT).circle(82, 24, 6, LIGHT).circle(48, 60, 7, (210, 48, 66, 255)).circle(31, 62, 4, (82, 160, 236, 255)).circle(65, 62, 4, (82, 160, 236, 255)).save("crown")
    bone, hole = (240, 234, 214, 255), (52, 34, 60, 255)
    icon = Icon().circle(48, 50, 29, bone).box(33, 62, 63, 86, bone, 5).circle(37, 52, 9, hole).circle(59, 52, 9, hole).circle(37, 52, 3, (255, 90, 70, 255)).circle(59, 52, 3, (255, 90, 70, 255)).polygon([(48, 60), (53, 69), (43, 69)], hole)
    for x in (41, 48, 55):
        icon.line([(x, 76), (x, 86)], 2, hole)
    icon.polygon([(18, 10), (32, 22), (48, 4), (64, 22), (78, 10), (74, 36), (22, 36)], GOLD).circle(48, 26, 5, (210, 48, 66, 255)).save("bone_king")


def board(size=128, scale=4):
    """Three pictures side by side: the front of a machine, the cloth of a table and a sign."""
    s = size * scale
    picture = Image.new("RGB", (s * 3, s), (40, 24, 40))
    draw = ImageDraw.Draw(picture)

    def box(x0, y0, x1, y1, color, corner=0, outline=None, width=2):
        draw.rounded_rectangle([x0 * scale, y0 * scale, x1 * scale, y1 * scale], corner * scale, fill=color, outline=outline, width=width * scale)

    # The machine: lamps, the window with the reels and the place of the tokens.
    box(0, 0, 127, 127, (150, 34, 52))
    box(3, 3, 124, 124, (176, 44, 62), 6, (240, 190, 84), 2)
    for i in range(9):
        x = 13 + i * 12.75
        for y in (11, 71):
            draw.ellipse([(x - 3) * scale, (y - 3) * scale, (x + 3) * scale, (y + 3) * scale], fill=(255, 236, 160) if i % 2 else (255, 176, 74))
    box(12, 18, 115, 64, (246, 238, 218), 3, (92, 52, 40), 2)
    for i, name in enumerate(("crown", "berries", "crown")):
        icon = Image.open(OUT / f"{name}.png").resize((30 * scale, 30 * scale))
        picture.paste(icon, (int((17 + i * 33) * scale), 26 * scale), icon)
    for x in (46, 80):
        box(x, 19, x + 2, 63, (92, 52, 40))
    box(30, 84, 97, 100, (60, 24, 40), 4, (240, 190, 84), 2)
    for i in range(3):
        box(18 + i * 34, 106, 42 + i * 34, 117, (240, 190, 84), 3)

    # The cloth, with a golden line and some cards.
    box(128, 0, 255, 127, (30, 92, 66))
    box(135, 7, 248, 120, (38, 112, 78), 8, (222, 182, 92), 2)
    for i in range(5):
        x = 143 + i * 20.5
        box(x, 76, x + 17, 102, (248, 244, 232), 2, (90, 60, 60), 1)
        middle, color = ((x + 8.5) * scale, 89 * scale), (200, 40, 52) if i % 2 else (40, 36, 56)
        draw.polygon([(middle[0], middle[1] - 24), (middle[0] + 18, middle[1]), (middle[0], middle[1] + 24), (middle[0] - 18, middle[1])], fill=color)
    box(180, 26, 203, 58, (140, 34, 52), 2, (222, 182, 92), 1)

    # The sign: a big token, with a star.
    box(256, 0, 383, 127, (62, 30, 58))
    box(259, 3, 380, 124, (84, 38, 72), 6, (240, 190, 84), 3)
    for radius, color in ((50, (184, 124, 40)), (46, (248, 204, 92)), (37, (214, 152, 52)), (34, (252, 218, 120))):
        draw.ellipse([(320 - radius) * scale, (64 - radius) * scale, (320 + radius) * scale, (64 + radius) * scale], fill=color)
    star = [((320 + (28 if i % 2 == 0 else 12) * math.sin(math.pi * i / 5)) * scale, (65 - (28 if i % 2 == 0 else 12) * math.cos(math.pi * i / 5)) * scale) for i in range(10)]
    draw.polygon(star, fill=(170, 60, 66))
    picture.resize((size * 3, size), Image.LANCZOS).save(DEMO / "world/textures/games.png", optimize=True)


if __name__ == "__main__":
    symbols()
    board()
