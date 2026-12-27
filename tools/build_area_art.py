"""Desenha por código o atlas das áreas e os ícones das habilidades de área.

Saídas: assets/vfx/area_props.png (uma linha por tema, 4 quadros de 16×24,
pés no centro da base) e os ícones 32×32 em assets/sprites/spells.
A ordem de THEMES é a mesma de scripts/abilities/area_art.gd.
"""
from math import cos, pi, sin

from PIL import Image, ImageDraw

import build_specialization_icons  # noqa: F401  (registra as cores das escolas)
from build_area_skills import ROOT, SPELLS
from build_icons_v9_t2 import background, canvas, outline

THEMES = ("blades shields sunbeams rocks petals arrows smoke shadows flames runes "
          "sparks hands corruption brambles winds flowers").split()
W, H, FRAMES = 16, 24, 4


def cell():
    im = Image.new("RGBA", (W, H))
    return im, ImageDraw.Draw(im)


def blades(f):
    im, d = cell()
    d.polygon([(8, 1), (11, 5), (10, 16), (6, 16), (5, 5)], "#7f97bd")
    d.polygon([(8, 1), (8, 16), (6, 16), (5, 5)], "#d9ecff")
    d.line([(8, 2), (8, 15)], "#ffffff")
    d.rectangle((3, 16, 12, 17), "#d9a441")
    d.rectangle((7, 18, 8, 21), "#6e4326")
    d.rectangle((7, 22, 8, 23), "#f3cf72")
    y = 3 + f * 3
    d.line([(6, y + 2), (9, y - 1)], "#ffffff", 2)
    return im


def shields(f):
    im, d = cell()
    d.polygon([(2, 7), (8, 4), (14, 7), (13, 16), (8, 22), (3, 16)], "#29466f")
    d.polygon([(3, 8), (8, 5), (13, 8), (12, 16), (8, 20), (4, 16)], "#5f8fcb")
    d.polygon([(3, 8), (8, 5), (8, 20), (4, 16)], "#8fbdf0")
    d.line([(8, 8), (8, 17)], "#f5d27a", 2)
    d.line([(5, 11), (11, 11)], "#f5d27a", 2)
    x = 4 + f * 2
    d.line([(x, 15), (x + 2, 8)], "#ffffff")
    return im


def sunbeams(f):
    im, d = cell()
    w = (3, 4, 5, 4)[f]
    d.rectangle((8 - w, 0, 7 + w, 20), (255, 214, 110, 70))
    d.rectangle((8 - w + 2, 0, 5 + w, 21), (255, 236, 160, 130))
    d.rectangle((7, 0, 8, 22), (255, 255, 235, 230))
    d.ellipse((8 - w - 1, 18, 7 + w + 1, 23), (255, 226, 130, 170))
    for i in range(3):
        y = (19 - f * 4 - i * 7) % 20
        x = (4, 11, 7)[i]
        d.point([(x, y), (x + 1, y)], "#fffbe0")
    return im


def rocks(f):
    im, d = cell()
    up = (0, 3, 5, 2)[f]
    d.polygon([(3, 23), (4, 13 - up), (8, 9 - up), (12, 14 - up), (13, 23)], "#4a3324")
    d.polygon([(4, 22), (5, 14 - up), (8, 10 - up), (9, 22)], "#a97c4d")
    d.polygon([(9, 22), (8, 11 - up), (11, 15 - up), (12, 22)], "#74502f")
    d.line([(6, 15 - up), (8, 11 - up)], "#e0b67c")
    for x, y in ((1, 17 - up), (14, 15 - up), (2, 10 - up)):
        d.rectangle((x, max(0, y), x + 1, max(0, y) + 1), "#c39a63")
    return im


def petals(f):
    im, d = cell()
    # Punho de ki sobre uma pétala de luz.
    glow = (150, 200, 235, 190)[f]
    d.ellipse((1, 8, 14, 21), (255, 150, 60, glow // 3))
    d.polygon([(8, 4), (12, 11), (8, 22), (3, 11)], (255, 170, 80, glow))
    d.rounded_rectangle((4, 9, 11, 16), 2, "#ffd9a0")
    for x in (4, 6, 8, 10):
        d.rectangle((x, 8 - f % 2, x + 1, 11), "#fff3d6")
    d.line([(4, 13), (11, 13)], "#c9783a")
    d.rectangle((6, 17, 9, 20), "#e39a55")
    return im


def flame_shape(d, x, base, h, w, sway, tones):
    for i, tone in enumerate(tones):
        k = 1 - i * .3
        hh, ww = h * k, max(1, w * k)
        d.polygon([(x - ww, base - hh * .28), (x - ww * .6, base), (x + ww * .6, base), (x + ww, base - hh * .28),
                   (x + ww * .45 + sway * .5, base - hh * .6), (x + sway, base - hh), (x - ww * .5 + sway * .3, base - hh * .55)], tone)


HOT = ("#c2331b", "#f5791f", "#ffc93d", "#fff3b8")


def arrows(f):
    im, d = cell()
    d.line([(8, 22), (11, 5)], "#8a5a30", 2)
    d.polygon([(10, 5), (13, 2), (14, 7), (11, 9)], "#e9e2cf")
    d.line([(11, 8), (13, 3)], "#b5472e")
    flame_shape(d, 7, 23, (11, 14, 12, 15)[f], 4, (-1, 1, 2, 0)[f], HOT)
    return im


def smoke(f):
    im, d = cell()
    a = (210, 190, 165, 185)[f]
    for i, (x, y, r) in enumerate(((8, 16, 6), (4, 13, 4), (12, 12, 4), (8, 8 - f % 2, 4))):
        y -= (f + i) % 3
        d.ellipse((x - r, y - r, x + r, y + r), (52, 104, 38, a))
        d.ellipse((x - r + 1, y - r + 1, x + r - 2, y + r - 2), (108, 178, 58, a))
        d.ellipse((x - r + 2, y - r + 1, x, y - 1), (190, 238, 110, a))
    d.point([(3, 6 - f), (13, 4 + f)], "#e4ff9c")
    return im


def shadows(f):
    im, d = cell()
    s = (-1, 0, 1, 0)[f]
    flame_shape(d, 8, 23, 20 - f % 2 * 2, 6, s * 2, ("#1c1033", "#432273", "#7a45c7"))
    d.polygon([(4 + s, 9), (12 + s, 5), (9 + s, 11), (6 + s, 13)], "#e6dcff")
    d.line([(5 + s, 9), (11 + s, 6)], "#ffffff")
    return im


def flames(f):
    im, d = cell()
    flame_shape(d, 5, 23, (12, 16, 11, 14)[f], 4, (-1, 1, 2, -2)[f], HOT[:3])
    flame_shape(d, 10, 23, (20, 16, 21, 18)[f], 5, (2, -1, -2, 1)[f], HOT)
    d.point([(3 + f * 3, 4 + f), (12 - f * 2, 1 + f)], "#ffe07a")
    return im


def runes(f):
    im, d = cell()
    y = (0, -1, -2, -1)[f]
    d.ellipse((1, 6 + y, 14, 19 + y), (90, 90, 235, 70))
    d.polygon([(8, 3 + y), (14, 12 + y), (8, 21 + y), (2, 12 + y)], "#3b3aa0")
    d.polygon([(8, 5 + y), (12, 12 + y), (8, 19 + y), (4, 12 + y)], "#7f86ff")
    d.line([(8, 7 + y), (8, 17 + y)], "#ffffff")
    d.line([(8, 9 + y), (11, 12 + y)], "#e4e6ff")
    d.line([(8, 14 + y), (5, 11 + y)], "#e4e6ff")
    return im


def sparks(f):
    im, d = cell()
    path = (((8, 23), (5, 16), (10, 12), (6, 4)), ((8, 23), (11, 17), (6, 11), (10, 3)),
            ((8, 23), (6, 18), (11, 13), (8, 6)), ((8, 23), (10, 15), (5, 10), (9, 2)))[f]
    d.line(path, "#4d6fe0", 3)
    d.line(path, "#dfeaff", 1)
    x, y = path[2]
    d.line([(x, y), (x + (4 if f % 2 else -4), y - 3)], "#a9c2ff")
    d.ellipse((4, 21, 12, 23), (150, 180, 255, 150))
    return im


def hands(f):
    im, d = cell()
    y = (3, 1, 0, 2)[f]
    d.ellipse((2, 19, 13, 23), "#2b3a2f")
    d.rectangle((6, 11 + y, 9, 21), "#8fb59b")
    d.line([(6, 11 + y), (6, 21)], "#d8f5dc")
    d.rectangle((4, 8 + y, 11, 12 + y), "#b7d9bf")
    for i, (x, h) in enumerate(((3, 4), (6, 7), (9, 6), (12, 3))):
        curl = (f + i) % 2
        d.line([(4 + i * 2 + i // 2, 8 + y), (x, 8 + y - h + curl)], "#d8f5dc", 1)
        d.point((x, 7 + y - h + curl), "#4c6a55")
    d.point([(5, 10 + y), (8, 10 + y)], "#6f957c")
    return im


def corruption(f):
    im, d = cell()
    r = (3, 4, 5, 3)[f]
    d.ellipse((1, 17, 14, 23), "#3a0f33")
    d.ellipse((3, 18, 12, 22), "#8e2168")
    y = 17 - f * 2
    d.ellipse((8 - r, y - r, 7 + r, y + r), "#4c1144")
    d.ellipse((9 - r, y - r + 1, 6 + r, y + r - 2), "#c23a8a")
    d.point([(9 - r + 1, y - 2), (9 - r + 2, y - 2)], "#ffc0e6")
    d.ellipse((11, 9 + f, 13, 11 + f), "#c23a8a")
    d.ellipse((2, 12 - f, 4, 14 - f), "#e05aa8")
    return im


def brambles(f):
    im, d = cell()
    s = (0, 1, 0, -1)[f]
    for color, dx, w in (("#1f3d1b", 0, 3), ("#58903a", 0, 1)):
        d.line([(5, 23), (3 + s, 15), (7 + s, 9), (5 + s, 2)], color, w)
        d.line([(10, 23), (13 + s, 16), (9 + s, 11), (12 + s, 5)], color, w)
    for x, y, q in ((3, 15, -2), (7, 9, 2), (13, 16, 2), (9, 11, -2), (5, 5, -2)):
        d.line([(x + s, y), (x + s + q, y - 2)], "#dff0a8")
    d.rectangle((11 + s, 4, 13 + s, 6), "#d8415f")
    d.point((12 + s, 4), "#ffb3c0")
    return im


def winds(f):
    im, d = cell()
    a = f * 5
    for y, w in ((5, 7), (11, 5), (17, 3)):
        d.arc((8 - w, y - 3, 7 + w, y + 3), a * 18, a * 18 + 220, "#ffffff", 1)
        d.arc((8 - w + 1, y - 2, 6 + w, y + 4), a * 18 + 180, a * 18 + 330, "#8ed8c8", 1)
    return im


def flowers(f):
    im, d = cell()
    y = (1, 0, 0, 1)[f]
    d.line([(8, 23), (8, 13 + y)], "#4f9a4a", 2)
    d.polygon([(8, 20), (3, 16), (6, 21)], "#7cc65a")
    d.ellipse((1, 4 + y, 14, 17 + y), (255, 240, 170, 60 + f % 2 * 40))
    for i in range(5):
        a = i * 2 * pi / 5 - pi / 2
        x, yy = 7.5 + cos(a) * 3.6, 10 + y + sin(a) * 3.6
        d.ellipse((x - 2, yy - 2, x + 2, yy + 2), "#fff6d2")
        d.point((round(x), round(yy) - 1), "#ffffff")
    d.ellipse((6, 8 + y, 9, 12 + y), "#ffb93b")
    d.point([(2 + f * 3, 3), (13 - f * 2, 5)], "#fff9d6")
    return im


def atlas():
    sheet = Image.new("RGBA", (W * FRAMES, H * len(THEMES)))
    for row, theme in enumerate(THEMES):
        for f in range(FRAMES):
            sheet.alpha_composite(globals()[theme](f), (f * W, row * H))
    return sheet


def tint(color, alpha=255):
    return tuple(round(255 * c) for c in color[:3]) + (alpha,)


def spell_icon(sp):
    plate = canvas()
    background(plate, sp["skill"])
    im = canvas()
    d = ImageDraw.Draw(im)
    prop = globals()[sp["theme"]]
    color = tint(sp["color"])
    if sp.get("zone"):
        # Zona: o tema de pé sobre um círculo no chão.
        d.ellipse((4, 19, 27, 28), tint(sp["color"], 110), color)
        for f, x, y in ((1, 2, 1), (3, 14, 1), (0, 8, 4)):
            im.alpha_composite(prop(f), (x, y))
        d.arc((4, 19, 27, 28), 10, 170, "#ffffff")
    else:
        # Área instantânea: o tema no centro de um clarão.
        for i in range(8):
            a = i * pi / 4 + pi / 8
            d.line([(16 + cos(a) * 9, 16 + sin(a) * 9), (16 + cos(a) * 13, 16 + sin(a) * 13)], color, 2)
        d.ellipse((6, 6, 25, 25), None, color, 2)
        im.alpha_composite(prop(1), (8, 4))
    plate.alpha_composite(outline(im))
    return plate


def passive_icon(kind):
    plate = canvas()
    background(plate, "elemental")
    im = canvas()
    d = ImageDraw.Draw(im)
    if kind == "area_reach":
        d.ellipse((11, 11, 20, 20), None, "#ffd76a", 2)
        for x, y in ((0, -1), (0, 1), (-1, 0), (1, 0)):
            cx, cy = 16 + x * 7, 16 + y * 7
            tip = (16 + x * 12, 16 + y * 12)
            d.polygon([tip, (cx + y * 4, cy + x * 4), (cx - y * 4, cy - x * 4)], "#fff3b8")
    elif kind == "zone_linger":
        d.ellipse((5, 21, 26, 28), "#a83f1e", "#ffd76a")
        im.alpha_composite(flames(1), (3, 2))
        d.ellipse((15, 6, 26, 17), "#f0fbff", "#5a7fc0", 2)
        d.line([(20, 8), (20, 12), (23, 12)], "#24406f")
    elif kind == "zone_force":
        d.ellipse((5, 20, 26, 28), "#a83f1e", "#ffd76a")
        for f, x in ((0, 1), (3, 15), (2, 8)):
            im.alpha_composite(flames(f), (x, 2))
    else:
        for r, c in ((12, "#6c8ecc"), (8, "#91e4ff"), (4, "#f0fbff")):
            d.arc((16 - r, 16 - r, 16 + r, 16 + r), 20, 340, c, 2)
        d.polygon([(25, 10), (30, 17), (22, 17)], "#ffd76a")
    plate.alpha_composite(outline(im))
    return plate


if __name__ == "__main__":
    atlas().save(ROOT / "assets/vfx/area_props.png")
    out = ROOT / "assets/sprites/spells"
    for sid, data in SPELLS.items():
        spell_icon(data).save(out / (sid + ".png"))
    for kind in ("area_reach", "zone_linger", "zone_force", "zone_pace"):
        passive_icon(kind).save(out / (kind + ".png"))
