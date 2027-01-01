"""Draws the secondary resource and editor artwork (Media/*.tga). Needs Pillow and numpy.

Run from the repository root: python tools/make_media.py [preview.png]
Fill textures are greyscale because the addon tints them; Frame textures hold
the dark outline and gloss and are never tinted; Glow textures are drawn
larger than the segment for the flash.
"""
import sys
import numpy as np
from PIL import Image, ImageDraw

SS = 4  # supersampling


def grid(w, h):
    y, x = np.mgrid[0:h * SS, 0:w * SS]
    return (x + 0.5) / SS, (y + 0.5) / SS


def cover(distance):
    """Signed distance in pixels (negative inside) to coverage."""
    return np.clip(0.5 - distance, 0, 1)


def polygon(x, y, points):
    """Signed distance to a convex polygon with clockwise (screen) points."""
    d = np.full_like(x, -1e9)
    outside = np.full_like(x, 1e9)
    for (ax, ay), (bx, by) in zip(points, points[1:] + points[:1]):
        length = np.hypot(bx - ax, by - ay)
        d = np.maximum(d, ((x - ax) * (by - ay) - (y - ay) * (bx - ax)) / length)
        t = np.clip(((x - ax) * (bx - ax) + (y - ay) * (by - ay)) / length ** 2, 0, 1)
        outside = np.minimum(outside, np.hypot(x - ax - t * (bx - ax), y - ay - t * (by - ay)))
    return np.where(d > 0, outside, d)


def save(name, w, h, rgb, alpha):
    """rgb is a float array or number (0..1); averaged premultiplied."""
    rgb = np.broadcast_to(np.asarray(rgb, float), (h * SS, w * SS))
    down = lambda a: a.reshape(h, SS, w, SS).mean((1, 3))
    a = down(alpha)
    c = np.where(a > 1e-4, down(rgb * alpha) / np.maximum(a, 1e-4), down(rgb))
    px = np.stack([c, c, c, a], -1)
    img = Image.fromarray((np.clip(px, 0, 1) * 255 + 0.5).astype("uint8"))
    img.save(f"Media/{name}.tga")


def frame(name, w, h, d, gloss, thickness=3.0):
    """Dark outline centred on the shape edge, plus a white gloss."""
    outline = cover(np.abs(d) - thickness / 2)
    inside = gloss * cover(d + thickness / 2)
    alpha = outline + inside * (1 - outline)
    save(name, w, h, np.where(alpha > 0, inside * (1 - outline) / np.maximum(alpha, 1e-6), 0) + 0.03, alpha)


def glow(name, w, h, d, reach):
    halo = np.clip(1 - np.maximum(d, 0) / reach, 0, 1) ** 2 * 0.7
    save(name, w, h, 1.0, np.where(d < 0, 1.0, halo))


def main():
    x, y = grid(64, 64)
    r = np.hypot(x - 32, y - 32)

    orb = r - 28
    light = np.hypot(x - 25, y - 21) / 42
    rim = np.clip((r - 18) / 10, 0, 1) ** 2 * np.clip((y - 30) / 30, 0, 1) * 0.25
    save("OrbFill", 64, 64, np.clip(1.0 - 0.62 * light ** 1.5 + rim, 0.3, 1), cover(orb))
    shine = np.clip(1 - np.hypot((x - 26) / 12, (y - 17) / 7), 0, 1) ** 0.6 * 0.75
    frame("OrbFrame", 64, 64, orb, shine)

    pts = [(18, 4), (62, 4), (46, 60), (2, 60)]
    slant = polygon(x, y, pts)
    save("SlantFill", 64, 64, 1.0 - 0.42 * np.clip((y - 4) / 56, 0, 1), cover(slant))
    frame("SlantFrame", 64, 64, slant, np.where(y < 26, 0.22, 0.0))

    # The slant turned by 90 degrees, still lit from the top.
    turned = polygon(x, y, [(4, 2), (60, 18), (60, 62), (4, 46)])
    save("SlantFillV", 64, 64, 1.0 - 0.42 * np.clip((y - 4) / 56, 0, 1), cover(turned))
    frame("SlantFrameV", 64, 64, turned, np.where(y < 26, 0.22, 0.0))

    pts = [(32, 3), (61, 32), (32, 61), (3, 32)]
    diamond = polygon(x, y, pts)
    facets = np.where(y < 32, np.where(x < 32, 1.0, 0.84), np.where(x < 32, 0.72, 0.56))
    save("DiamondFill", 64, 64, facets, cover(diamond))
    core = polygon(x, y, [(32, 17), (47, 32), (32, 47), (17, 32)])
    frame("DiamondFrame", 64, 64, diamond, cover(core) * 0.18)

    # Glows: the shape takes the middle half of the texture.
    glow("OrbGlow", 64, 64, r - 14, 17)
    glow("SlantGlow", 64, 64, polygon(x, y, [(25, 18), (47, 18), (39, 46), (17, 46)]), 15)
    glow("SlantGlowV", 64, 64, polygon(x, y, [(18, 17), (46, 25), (46, 47), (18, 39)]), 15)
    glow("DiamondGlow", 64, 64, polygon(x, y, [(32, 17.5), (46.5, 32), (32, 46.5), (17.5, 32)]), 17)

    x, y = grid(64, 32)
    shade = 0.95 - 0.35 * y / 32 + np.where(y < 5, 0.05, 0)
    save("BlockFill", 64, 32, shade, np.ones_like(x))
    box = np.hypot(np.maximum(np.abs(x - 32) - 16, 0) / 2, np.maximum(np.abs(y - 16) - 8, 0)) - 0.01
    glow("BlockGlow", 64, 32, box, 7.5)
    x, y = grid(32, 64)
    box = np.hypot(np.maximum(np.abs(x - 16) - 8, 0), np.maximum(np.abs(y - 32) - 16, 0) / 2) - 0.01
    glow("BlockGlowV", 32, 64, box, 7.5)


def preview(path):
    """Contact sheet at in-game sizes (x3), three of five filled."""
    sheet = Image.new("RGBA", (900, 460), (52, 60, 54, 255))

    def tex(name, w, h, tint=(255, 255, 255), a=1.0):
        im = np.asarray(Image.open(f"Media/{name}.tga").convert("RGBA").resize((w, h), Image.BILINEAR)).astype(float)
        im = im * (np.array([*tint, 255]) / 255)
        im[..., 3] *= a
        return Image.fromarray(im.astype("uint8"))

    def put(im, cx, cy):
        layer = Image.new("RGBA", sheet.size)
        layer.paste(im, (int(cx - im.width / 2), int(cy - im.height / 2)))
        sheet.alpha_composite(layer)

    rows = [("Orb", 24, 24, 29), ("Slant", 29, 24, 25), ("Diamond", 29, 29, 34), ("Block", 30, 16, 35)]
    for row, (shape, w, h, step) in enumerate(rows):
        for i in range(5):
            cx, cy = 90 + i * step * 3, 60 + row * 110
            put(tex(shape + "Fill", w * 3, h * 3, (30, 32, 38), 0.8), cx, cy)
            if i < 3:
                put(tex(shape + "Fill", w * 3, h * 3, (181, 255, 235)), cx, cy)
            if shape != "Block":
                put(tex(shape + "Frame", w * 3, h * 3), cx, cy)
        put(tex(shape + "Fill", w * 3, h * 3, (255, 154, 61)), 700, 60 + row * 110)
        put(tex(shape + "Glow", w * 6, h * 6, (255, 255, 255), 0.6), 700, 60 + row * 110)
    sheet.convert("RGB").save(path)


def editor_art():
    """White alpha masks, tinted by the editor theme."""
    x, y = grid(64, 64)
    radius = np.hypot(x - 32, y - 32)
    save("UiKnob", 64, 64, 1, cover(radius - 31.5))
    save("UiRing", 64, 64, 1, cover(abs(radius - 29) - 2))
    x, y = grid(128, 64)
    save("UiPill", 128, 64, 1, cover(np.hypot(np.maximum(abs(x - 64) - 32, 0), y - 32) - 31.5))

    # Draw on a 16-unit grid, with a consistent stroke across the navigation.
    def icon(name, lines=(), circles=(), boxes=()):
        mask = Image.new("L", (32 * SS, 32 * SS))
        draw = ImageDraw.Draw(mask)
        for shape, paths in [(draw.line, lines), (draw.ellipse, circles), (draw.rectangle, boxes)]:
            for path in paths:
                shape([v * 2 * SS for v in path], width=3 * SS, **(
                    {"fill": 255} if shape == draw.line else {"outline": 255}))
        save("Ui" + name, 32, 32, 1, np.asarray(mask) / 255)

    icon("General", [(1, 5, 5, 5), (9, 5, 15, 5), (1, 11, 8, 11), (12, 11, 15, 11)],
         [(5, 3, 9, 7), (8, 9, 12, 13)])
    icon("Layout", [(6, 2, 6, 14), (6, 8, 14, 8)], boxes=[(1, 2, 15, 14)])
    icon("Player", [(2, 15, 2, 12, 5, 10, 11, 10, 14, 12, 14, 15)], [(5, 1, 11, 7)])
    icon("Target", [(8, 0, 8, 5), (8, 11, 8, 16), (0, 8, 5, 8), (11, 8, 16, 8)], [(2, 2, 14, 14)])
    icon("Secondary", [(1, 8, 4, 5, 7, 8, 4, 11, 1, 8), (9, 8, 12, 5, 15, 8, 12, 11, 9, 8)])
    icon("Profiles", [(2, 8, 8, 11, 14, 8), (2, 11, 8, 14, 14, 11), (1, 5, 8, 2, 15, 5, 8, 8, 1, 5)])
    icon("Transfer", [(4, 2, 4, 13), (1, 10, 4, 13, 7, 10), (12, 14, 12, 3), (9, 6, 12, 3, 15, 6)])
    icon("Minus", [(2, 8, 14, 8)])
    icon("Plus", [(2, 8, 14, 8), (8, 2, 8, 14)])
    icon("Grip", [(4, 14, 14, 4), (10, 14, 14, 10)])
    icon("Chevron", [(2, 5, 8, 11, 14, 5)])
    icon("Close", [(2, 2, 14, 14), (2, 14, 14, 2)])


main()
editor_art()
if len(sys.argv) > 1:
    preview(sys.argv[1])
