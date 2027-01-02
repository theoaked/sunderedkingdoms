"""Lajes de cinco cidades e arandelas das masmorras. Requer Pillow."""
import argparse
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageColor

DEST = Path(__file__).resolve().parents[1] / "assets/tiles"
# Ordem de SEATS. Argamassa, pedra, quina clara, face do meio-fio.
STONE = [
    ("675949", "b3a58a", "d9c9a6", "827057"),
    ("715747", "bf9b7e", "e6c8a0", "91684c"),
    ("515563", "9aa4ac", "c9d0c8", "687487"),
    ("855735", "e0b77b", "ffe3aa", "aa7846"),
    ("576781", "a4b6cc", "e6f4fa", "778aa3"),
]


def tone(color, amount):
    return tuple(max(0, min(255, n + amount)) for n in color)


def sidewalk(style, variation):
    rng = random.Random(style*16 + variation)
    seam, rock, light, edge = [ImageColor.getrgb("#"+h) for h in STONE[style]]
    tile = Image.new("RGB", (32, 32), seam)
    d = ImageDraw.Draw(tile)
    # Quatro lajes cortadas, cantos gastos, juntas de um pixel.
    for y in (0, 16):
        for x in (0, 16):
            base = tone(rock, rng.randrange(-6, 7))
            d.rounded_rectangle((x, y, x+14, y+14), radius=2, fill=edge)
            d.rounded_rectangle((x, y, x+13, y+13), radius=2, fill=base)
            d.line((x+2, y, x+11, y), light)
            d.line((x, y+2, x, y+11), tone(base, 17))
            d.point((x+1, y+1), light)
            for _ in range(6):
                u, v = x+rng.randint(2, 10), y+rng.randint(2, 12)
                d.line((u, v, u+rng.randint(0, 2), v), tone(base, rng.choice([-12, 10])))
            if rng.random() < .45:
                d.line((x+10, y+13, x+9, y+12, x+7, y+12), tone(base, -21))
                d.point((x+9, y+11), light)
    return tile


def pavement():
    atlas = Image.new("RGB", (512, 480))
    for style, colors in enumerate(STONE):
        seam, rock, light, edge = ["#"+s for s in colors]
        for variation in range(3):
            tile = sidewalk(style, variation)
            for mask in range(16):
                slab = tile.copy()
                for side in range(4):
                    # O bit indica borda livre, na ordem N, L, S, O.
                    if mask & (1 << side):
                        d = ImageDraw.Draw(slab)
                        d.rectangle((0, 0, 31, 3), edge)
                        d.line((0, 0, 31, 0), seam)
                        d.line((0, 1, 31, 1), light if side in (0, 3) else rock)
                        d.line((0, 2, 31, 2), rock if side in (0, 3) else edge)
                        for u in (0, 16):
                            d.line((u, 1, u, 3), seam)
                            d.point((u+1, 1), light)
                    slab = slab.transpose(Image.Transpose.ROTATE_90)
                atlas.paste(slab, (mask*32, (style*3+variation)*32))
    return atlas


# Ferro batido, arco de cobre, rebites e fundo de brasas.
BRACKET = [
    ".___.....___.",
    ".#A#rrrrr#A#.",
    ".#hYhhhhhYh#.",
    "..#coooooc#..",
    "..#AcmcmcA#..",
    "...#AAaAA#...",
    "....#omc#....",
    "....#hAc#....",
    "...#Amamc#...",
    "...#ahAac#...",
    "....#mca#....",
    ".....#A#.....",
    "......#......",
]
PALETTE = dict(zip("#acmoAhYr_", ["#211623","#3f3040","#704436","#93604a","#d38138",
                                   "#bd8655","#fdba54","#ffeb98","#ff5820","#503344"]))


def sconces():
    atlas = Image.new("RGBA", (16*8, 24))
    for f in range(8):
        im = Image.new("RGBA", (16, 24))
        d = ImageDraw.Draw(im)
        for y, row in enumerate(BRACKET):
            for x, ch in enumerate(row):
                if ch != ".":
                    d.point((x+3, y+11), (22, 9, 23, 115))
        tip = (7, 8, 9, 8, 6, 5, 6, 7)[f]
        top = (2, 1, 2, 3, 2, 1, 2, 3)[f]
        # A raiz fica presa ao cesto. As duas línguas alternam altura.
        for offset, col in [(1, "#7c3023"), (0, "#ef541d")]:
            d.polygon([(4-offset, 11), (3-offset, 6+f%3), (6, 8), (tip-offset, top),
                       (9, 7), (11+offset, 5+(f+1)%3), (10+offset, 11)], col)
        d.polygon([(4, 10), (5, 7), (6, 8), (tip, top+2),
                   (9, 9), (10, 7), (10, 11), (5, 11)], "#ff9c24")
        d.polygon([(5, 10), (7, top+4), (8, 8), (9, 7+f%2), (9, 11), (6, 11)], "#ffe663")
        d.polygon([(6, 11), (7+f%2, 8), (8, 11)], "#fffbd3")
        for y, row in enumerate(BRACKET):
            for x, ch in enumerate(row):
                if ch != ".":
                    d.point((x+1, y+10), PALETTE[ch])
        d.point((4 if f < 4 else 11, 5-f%4), "#ffbe48")
        if f % 4 != 0:
            d.point((10 if f < 4 else 5, 4-f%4), "#ff8527")
        atlas.paste(im, (16*f, 0))
    return atlas


def glow():
    im = Image.new("RGBA", (96, 96))
    for y in range(96):
        for x in range(96):
            r = math.hypot(x-47.5, y-47.5)/48
            im.putpixel((x,y), (255, 145, 48, round(145*max(0, 1-r)**2.5)))
    return im


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    for name, image in [("city_walks", pavement()), ("wall_torch", sconces()), ("torch_light", glow())]:
        path = DEST / (name+".png")
        if args.check:
            old = Image.open(path)
            assert old.size == image.size and old.tobytes() == image.tobytes(), path
        else:
            image.save(path)
        print(name, image.size)
