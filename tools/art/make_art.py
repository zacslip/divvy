"""Makes the addon's pictures. No game art. Run: python tools/art/make_art.py  (needs Pillow)
From logo.png and title.png (zacslip's) it writes Divvy/Media/title.tga (2048x128, the bar across the window)
and icon.tga (128x128), and tools/curseforge/icon.png (400x400, the project icon)."""
import os

from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "Divvy", "Media")


def small(im, size):
    """Scaled down without dark or bright fringes round the edges."""
    return im.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA")


def icon(size):
    """The logo on a dark square, so it reads at any size and inside the round minimap button."""
    s = 800
    glow = Image.new("L", (s, s), 0)
    ImageDraw.Draw(glow).ellipse([80, 80, s - 80, s - 80], fill=150)
    im = Image.composite(Image.new("RGBA", (s, s), (92, 34, 20, 255)), Image.new("RGBA", (s, s), (22, 10, 8, 255)),
                         glow.filter(ImageFilter.GaussianBlur(90)))
    logo = Image.open(os.path.join(HERE, "logo.png"))
    im.alpha_composite(logo, ((s - logo.width) // 2, (s - logo.height) // 2))
    return small(im, (size, size))


def title():
    """The bar made long enough for the window: the end with the logo and the name, then the plain leather there
    and back seven times, joined at the rivets, then the other end."""
    bar = Image.open(os.path.join(HERE, "title.png"))
    a, b, h = 1023, 1672, bar.height                # two rivets with plain leather between them
    mid = bar.crop((a, 0, b, h))
    back = mid.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    parts = [bar.crop((0, 0, a, h))] + [mid, back] * 3 + [mid, bar.crop((b, 0, bar.width, h))]
    im, x = Image.new("RGBA", (sum(p.width for p in parts), h)), 0
    for part in parts:
        im.paste(part, (x, 0))
        x += part.width
    print("the bar's own shape: %.2f times as wide as high" % (im.width / h))
    return small(im, (2048, 128))


# The game wants sizes that are powers of two; the window shows the bar at its own shape again.
title().save(os.path.join(OUT, "title.tga"))
icon(128).save(os.path.join(OUT, "icon.tga"))
icon(400).save(os.path.join(HERE, "..", "curseforge", "icon.png"))
print("wrote title.tga, icon.tga and icon.png")
