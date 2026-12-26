"""Draws the addon's icon: a loot bag with a gold +1. Original artwork, no game art.
Run: python tools/curseforge/make_icon.py   (needs Pillow)
Writes icon.png (400, the CurseForge project icon) and YNMLootTracker/Media/icon.tga (64, in game)."""
import os

from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
S = 1600                                  # drawn big, then scaled down for smooth edges
GOLD, DARK = (255, 209, 64, 255), (40, 18, 10, 255)

img = Image.new("RGBA", (S, S), (58, 12, 10, 255))
glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(glow).ellipse([250, 250, S - 250, S - 250], fill=(200, 70, 30, 150))
img = Image.alpha_composite(img, glow.filter(ImageFilter.GaussianBlur(170)))
d = ImageDraw.Draw(img)

# The bag: an outline first, then the leather on top of it.
for grow, colour in ((34, DARK), (0, (150, 92, 44, 255))):
    d.ellipse([260 - grow, 520 - grow, 1340 + grow, 1440 + grow], fill=colour)
    d.polygon([(560 - grow, 640), (1040 + grow, 640), (1180 + grow, 260 - grow), (960, 340 - grow),
               (800, 230 - grow), (640, 340 - grow), (420 - grow, 260 - grow)], fill=colour)
shade = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(shade).ellipse([380, 600, 900, 1080], fill=(235, 170, 100, 110))
img = Image.alpha_composite(img, shade.filter(ImageFilter.GaussianBlur(90)))
d = ImageDraw.Draw(img)
d.rounded_rectangle([500, 540, 1100, 640], radius=50, fill=GOLD, outline=DARK, width=20)   # the tie


def bar(box):
    d.rounded_rectangle(box, radius=26, fill=GOLD, outline=DARK, width=26)


# +1, as plain shapes so it needs no font.
d.rounded_rectangle([470, 990, 810, 1110], radius=26, fill=GOLD, outline=DARK, width=26)
bar([580, 880, 700, 1220])
d.rectangle([500, 1016, 780, 1084], fill=GOLD)          # join the two bars of the plus
d.polygon([(900, 960), (1060, 800), (1060, 960)], fill=GOLD, outline=DARK, width=26)
bar([970, 800, 1110, 1260])
d.polygon([(945, 940), (1010, 875), (1010, 940)], fill=GOLD)

d.rectangle([0, 0, S - 1, S - 1], outline=(196, 148, 58, 255), width=60)
img.resize((400, 400), Image.LANCZOS).save(os.path.join(HERE, "icon.png"))
media = os.path.join(HERE, "..", "..", "YNMLootTracker", "Media")
os.makedirs(media, exist_ok=True)
img.resize((64, 64), Image.LANCZOS).save(os.path.join(media, "icon.tga"))
print("wrote icon.png and Media/icon.tga")
