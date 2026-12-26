"""Draws the window's title plate and crest ring. Original artwork, no game art (the Horde / Alliance sign
inside the ring is the game's own, shown by the game). Run: python tools/art/make_header.py  (needs Pillow)
Writes YNMLootTracker/Media/title.tga (512x64) and ring.tga (128x128)."""
import os

from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "YNMLootTracker", "Media")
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


def title():
    size = (512 * K, 64 * K)
    w, h = size

    def plate(inset):
        """A bar with stepped, pointed ends."""
        i = inset * K
        l, r, t, b, m = 14 * K + i * 1.4, w - 14 * K - i * 1.4, 7 * K + i, h - 7 * K - i, h / 2
        s, p = 20 * K, 7 * K
        return lambda d: d.polygon([(l, m), (l + s, t + p), (l + s + p, t), (r - s - p, t), (r - s, t + p), (r, m),
                                    (r - s, b - p), (r - s - p, b), (l + s + p, b), (l + s, b - p)], fill=255)
    im = Image.new("RGBA", size, (0, 0, 0, 0))
    for inset, top, bottom in ((0, (30, 20, 12), (14, 9, 5)), (1.5, (236, 190, 104), (112, 72, 28)),
                               (4, (70, 44, 18), (150, 104, 46)), (5.5, (22, 18, 17), (44, 32, 26))):
        im = Image.alpha_composite(im, layer(size, plate(inset), top, bottom))
    d = ImageDraw.Draw(im)
    for x in (27 * K, w - 27 * K):        # a gold stud at each end
        for r, c in ((5, (40, 24, 10, 255)), (3.8, (214, 162, 74, 255)), (1.6, (255, 232, 170, 255))):
            d.ellipse([x - r * K, h / 2 - r * K, x + r * K, h / 2 + r * K], fill=c)
    return shadow(im, 3 * K).resize((512, 64), Image.LANCZOS)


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
    return shadow(im, 3 * K).resize((128, 128), Image.LANCZOS)


title().save(os.path.join(OUT, "title.tga"))
ring().save(os.path.join(OUT, "ring.tga"))
print("wrote title.tga and ring.tga")
