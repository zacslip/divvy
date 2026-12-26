"""Makes the addon's pictures. No game art. Run: python tools/art/make_art.py  (needs Pillow)
From logo.png and title.png (zacslip's), and a ring drawn here, it writes Divvy/Media/title.tga (2048x64, the bar
across the window), ring.tga (256x256, the logo in its ring) and icon.tga (128x128), and
tools/curseforge/icon.png (400x400, the project icon)."""
import os

from PIL import Image, ImageChops, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "Divvy", "Media")
K = 4                                     # drawn 4x, then scaled down for smooth edges


def fade(size, top, bottom):
    """A top-to-bottom colour fade."""
    im = Image.new("RGBA", size)
    d = ImageDraw.Draw(im)
    for y in range(size[1]):
        t = y / (size[1] - 1)
        d.line([(0, y), (size[0], y)], fill=tuple(int(a + (b - a) * t) for a, b in zip(top, bottom)) + (255,))
    return im


def layer(size, shape, top, bottom):
    """A shape (drawn by shape(draw)) filled with a fade."""
    mask = Image.new("L", size, 0)
    shape(ImageDraw.Draw(mask))
    im = fade(size, top, bottom)
    im.putalpha(mask)
    return im


def shadow(im, blur):
    a = im.split()[3].filter(ImageFilter.GaussianBlur(blur)).point(lambda v: int(v * 0.8))
    s = Image.new("RGBA", im.size, (0, 0, 0, 0))
    s.putalpha(a)
    return Image.alpha_composite(s, im)


def ring():
    size = (128 * K, 128 * K)
    c = 64 * K

    def disc(r):
        return lambda d: d.ellipse([c - r * K, c - r * K, c + r * K, c + r * K], fill=255)
    im = Image.new("RGBA", size, (0, 0, 0, 0))
    for r, top, bottom in ((58, (28, 18, 10), (12, 8, 4)), (56, (232, 186, 102), (104, 66, 26)),
                           (51, (74, 48, 22), (160, 112, 52)), (48, (30, 22, 20), (10, 7, 6))):
        im = Image.alpha_composite(im, layer(size, disc(r), top, bottom))
    # A soft light in the middle, so the sign stands out from the dark.
    glow = Image.new("L", size, 0)
    ImageDraw.Draw(glow).ellipse([c - 30 * K, c - 30 * K, c + 30 * K, c + 30 * K], fill=110)
    glow = glow.filter(ImageFilter.GaussianBlur(12 * K))
    inner = Image.new("L", size, 0)
    disc(48)(ImageDraw.Draw(inner))
    light = Image.new("RGBA", size, (120, 84, 60, 0))
    light.putalpha(ImageChops.multiply(glow, inner))
    im = Image.alpha_composite(im, light)
    d = ImageDraw.Draw(im)
    for x, y in ((0, -53.5), (0, 53.5), (-53.5, 0), (53.5, 0)):      # four studs on the rim
        for r, col in ((5, (40, 24, 10, 255)), (3.6, (222, 172, 84, 255)), (1.5, (255, 236, 180, 255))):
            d.ellipse([c + (x - r) * K, c + (y - r) * K, c + (x + r) * K, c + (y + r) * K], fill=col)
    logo = Image.open(os.path.join(HERE, "logo.png"))
    logo = small(logo, (logo.width * 76 * K // logo.height, 76 * K))
    im.alpha_composite(shadow(logo, 2 * K), (int(c - logo.width / 2), int(c - logo.height / 2)))
    return small(shadow(im, 3 * K), (256, 256))


def title():
    """The bar made long enough for the window: its plain right end (mirrored for the left, so the pouch printed
    on it isn't there twice), and between them the middle, there and back, joined at the rivets."""
    bar = Image.open(os.path.join(HERE, "title.png"))
    a, b, h = 295, 1891, bar.height                 # the first and last rivets of the middle
    end, mid = bar.crop((b, 0, bar.width, h)), bar.crop((a, 0, b, h))
    flip = Image.Transpose.FLIP_LEFT_RIGHT
    parts = [end.transpose(flip), mid.transpose(flip), mid, mid.transpose(flip), mid, end]
    im, x = Image.new("RGBA", (sum(p.width for p in parts), h)), 0
    for part in parts:
        im.paste(part, (x, 0))
        x += part.width
    return small(im, (2048, 64))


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


# The game wants sizes that are powers of two; the window shows the bar at its own shape again.
ring().save(os.path.join(OUT, "ring.tga"))
title().save(os.path.join(OUT, "title.tga"))
icon(128).save(os.path.join(OUT, "icon.tga"))
icon(400).save(os.path.join(HERE, "..", "curseforge", "icon.png"))
print("wrote title.tga, ring.tga, icon.tga and icon.png")
