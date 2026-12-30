"""Makes paper.png, for the notice board and its menu. Run it here: python3 make_paper.py"""
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

random.seed(11)
W, H = 96, 128
grain = Image.effect_noise((W, H), 26).filter(ImageFilter.GaussianBlur(1.2))
paper = Image.new("RGB", (W, H))
for y in range(H):
    for x in range(W):
        # Darker at the borders, as if it had been in the rain.
        edge = min(x, y, W - 1 - x, H - 1 - y)
        k = 0.95 + (grain.getpixel((x, y)) - 128) / 128 * 0.25 - max(0, 7 - edge) * 0.022
        paper.putpixel((x, y), tuple(min(255, int(c * k)) for c in (238, 220, 178)))
draw = ImageDraw.Draw(paper)
ink = (92, 70, 52)
draw.rectangle((22, 16, 73, 22), fill=ink)
for y in range(34, 108, 9):
    x = 14
    end = 82 if y < 95 else 48
    while x < end:
        word = min(random.randint(6, 16), end - x)
        draw.rectangle((x, y, x + word, y + 2), fill=ink)
        x += word + 4
# The nail.
draw.ellipse((44, 4, 51, 11), fill=(70, 66, 74))
draw.ellipse((45, 5, 48, 8), fill=(150, 148, 158))
paper.save(Path(__file__).parent.parent / "paper.png")
