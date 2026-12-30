"""Ícones do mapa-múndi e do minimapa, o do Retorno à residência e o da esquiva.

    python tools/build_map_icons.py

Gera assets/ui/map_icons.png (uma fileira de células de 20 × 20, na ordem de
ORDER, a mesma de scenes/ui/map_icons.gd) e assets/ui/recall.png e dodge.png (32 × 32).

Três famílias, para reconhecer pela forma e pela cor:
  - lugares: desenho solto (castelo, casas, tenda, gruta);
  - serviços: placa colorida de 16 × 16 com um símbolo claro;
  - missões: "!" (roxo na história principal, ciano na estrela caída) e "?" soltos; "active" é branco para receber a cor da missão.
"""
from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / "assets" / "ui"
CELL = 20
INK = (22, 16, 14, 255)
CREAM = (255, 246, 220, 255)

ORDER = ["city", "port", "village", "ruin", "camp", "dungeon", "exit",
         "home", "house", "coach", "boat", "stable", "tavern", "store", "weapons", "armor", "potions", "magic",
         "bank", "guild", "leather", "carpentry", "court",
         "star", "main", "available", "turn_in", "active", "pin"]

PLATES = {
    "home": ((38, 158, 92), """
....##....
...####...
..######..
.########.
##########
.########.
.###++###.
.###++###.
.###++###.
.........."""),
    "house": ((92, 128, 60), """
..###.....
.#####....
##+++##...
##+++##...
.#####....
..###.....
...#......
...###....
...#......
...###...."""),
    "coach": ((40, 104, 200), """
..######..
.##.##.##.
##..##..##
#...##...#
##########
##########
#...##...#
##..##..##
.##.##.##.
..######.."""),
    "boat": ((24, 140, 170), """
....##....
...#..#...
....##....
..######..
....##....
#...##...#
##..##..##
.##.##.##.
..######..
....##...."""),
    "stable": ((136, 84, 44), """
..######..
.########.
###....###
##......##
##......##
##......##
##......##
###....###
.##....##.
.###..###."""),
    "tavern": ((214, 128, 22), """
.##.###...
########..
########..
#+#+#+####
#+#+#+#..#
#+#+#+#..#
#+#+#+####
#+#+#+#...
#######...
.........."""),
    "store": ((30, 142, 128), """
##########
##++##++##
##++##++##
.#..##..#.
.#......#.
.########.
.########.
.#......#.
.#......#.
.........."""),
    "weapons": ((190, 44, 40), """
##......##
###....###
.###..###.
..######..
...####...
..######..
+###..###+
.++....++.
+++....+++
+........+"""),
    "armor": ((92, 108, 132), """
.########.
##########
####++####
####++####
##++++++##
####++####
.###++###.
.########.
..######..
....##...."""),
    "potions": ((206, 60, 140), """
...####...
....##....
....##....
...####...
..#....#..
.#.....+#.
.#++++++#.
.#++++++#.
..######..
.........."""),
    "magic": ((122, 62, 200), """
....##....
....##....
...####...
##########
.########.
..######..
..######..
.###..###.
.##....##.
.........."""),
    "bank": ((196, 156, 20), """
..######..
.########.
###++++###
##++######
###++++###
######++##
###++++###
.########.
..######..
.........."""),
    "guild": ((112, 82, 58), """
.#########
##########
.#++++++#.
.########.
.#++++++#.
.########.
.#++++###.
.########.
##########
#########."""),
    "leather": ((168, 92, 40), """
...####...
..#....#..
.########.
##########
##++++++##
##+####+##
##########
##########
.########.
.........."""),
    "carpentry": ((150, 120, 74), """
.######...
#########.
#########.
.######...
...##.....
...##.....
...##.....
...##.....
...##.....
...##....."""),
    "court": ((150, 30, 78), """
#...##...#
##..##..##
##.####.##
##########
##########
##########
.########.
.++++++++.
.########.
.........."""),
}


def shade(c, k):
    return tuple(max(0, min(255, round(v * k))) for v in c[:3]) + (255,)


def outline(im):
    """Contorno escuro de 1 px em volta de tudo que foi desenhado."""
    src = im.copy()
    a = src.split()[3].load()
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            if a[x, y]:
                continue
            if any(0 <= x + dx < im.width and 0 <= y + dy < im.height and a[x + dx, y + dy]
                   for dx in (-1, 0, 1) for dy in (-1, 0, 1)):
                px[x, y] = INK
    return im


def plate(color, glyph):
    im = Image.new("RGBA", (CELL, CELL))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((2, 2, 17, 17), 3, INK)
    d.rounded_rectangle((3, 3, 16, 16), 2, shade(color, 1.0))
    d.line((4, 3, 15, 3), shade(color, 1.45))
    d.line((4, 16, 15, 16), shade(color, 0.66))
    for y, row in enumerate(glyph.strip("\n").split("\n")):
        for x, ch in enumerate(row):
            if ch == "#":
                im.putpixel((5 + x, 5 + y), CREAM)
                if y + 1 < 10:
                    below = im.getpixel((5 + x, 6 + y))
                    if below[:3] == shade(color, 1.0)[:3]:
                        im.putpixel((5 + x, 6 + y), shade(color, 0.6))
            elif ch == "+":
                im.putpixel((5 + x, 5 + y), shade(color, 0.42))
    return im


def castle(roof, flag):
    im = Image.new("RGBA", (CELL, CELL))
    d = ImageDraw.Draw(im)
    wall, dark = (214, 204, 186, 255), (150, 138, 126, 255)
    d.rectangle((4, 10, 15, 17), wall)
    for x in (6, 9, 12):
        d.rectangle((x, 9, x + 1, 9), wall)
    for x in (1, 14):
        d.rectangle((x, 7, x + 4, 17), wall)
        d.line((x + 4, 8, x + 4, 17), dark)
        d.polygon([(x, 6), (x + 4, 6), (x + 2, 2)], roof)
        d.rectangle((x + 2, 10, x + 2, 12), INK)
    d.rectangle((8, 12, 11, 17), INK)
    d.rectangle((9, 13, 10, 17), (96, 60, 34, 255))
    d.line((10, 2, 10, 8), INK)
    d.rectangle((10, 2, 13, 4), flag)
    return im


def city():
    return outline(castle((206, 58, 44, 255), (255, 206, 60, 255)))


def port():
    im = castle((44, 116, 206, 255), (255, 255, 255, 255))
    d = ImageDraw.Draw(im)
    for x in range(1, 19):
        d.line((x, 16 + (x // 2) % 2, x, 18), (60, 168, 226, 255))
    d.line((1, 18, 18, 18), (28, 98, 168, 255))
    return outline(im)


def village():
    im = Image.new("RGBA", (CELL, CELL))
    d = ImageDraw.Draw(im)
    for x, y, roof in ((9, 5, (176, 96, 48, 255)), (2, 9, (222, 134, 56, 255))):
        d.rectangle((x + 1, y + 4, x + 7, y + 8), (240, 224, 186, 255))
        d.polygon([(x, y + 4), (x + 8, y + 4), (x + 4, y)], roof)
        d.rectangle((x + 3, y + 6, x + 4, y + 8), (92, 56, 34, 255))
    return outline(im)


def ruin():
    im = Image.new("RGBA", (CELL, CELL))
    d = ImageDraw.Draw(im)
    stone, dark = (176, 178, 186, 255), (116, 118, 130, 255)
    for x, top in ((3, 5), (8, 10), (13, 7)):
        d.rectangle((x, top, x + 3, 15), stone)
        d.line((x + 3, top + 1, x + 3, 15), dark)
        im.putpixel((x, top), (0, 0, 0, 0))
    d.rectangle((2, 4, 8, 5), stone)
    d.rectangle((2, 16, 17, 17), dark)
    return outline(im)


def camp():
    im = Image.new("RGBA", (CELL, CELL))
    d = ImageDraw.Draw(im)
    d.polygon([(2, 16), (17, 16), (10, 5), (9, 5)], (204, 52, 38, 255))
    d.polygon([(11, 5), (17, 16), (13, 16)], (142, 30, 28, 255))
    d.polygon([(7, 16), (12, 16), (9, 9)], INK)
    d.line((8, 2, 11, 6), (232, 220, 190, 255))
    d.line((11, 2, 8, 6), (232, 220, 190, 255))
    return outline(im)


def dungeon():
    im = Image.new("RGBA", (CELL, CELL))
    d = ImageDraw.Draw(im)
    d.pieslice((2, 3, 17, 26), 180, 360, (128, 118, 146, 255))
    d.rectangle((2, 14, 17, 17), (128, 118, 146, 255))
    for x, y in ((4, 9), (14, 8), (8, 4), (15, 14), (3, 14)):
        d.rectangle((x, y, x + 1, y), (182, 172, 200, 255))
    d.pieslice((5, 7, 14, 24), 180, 360, (30, 12, 44, 255))
    d.rectangle((5, 15, 14, 17), (30, 12, 44, 255))
    for x in (7, 11):
        d.rectangle((x, 11, x + 1, 12), (214, 104, 255, 255))
    return outline(im)


def stairs():
    im = Image.new("RGBA", (CELL, CELL))
    d = ImageDraw.Draw(im)
    for i in range(4):
        d.rectangle((3 + i * 4, 14 - i * 3, 6 + i * 4, 17), (72, 216, 204, 255))
        d.line((3 + i * 4, 14 - i * 3, 6 + i * 4, 14 - i * 3), (196, 255, 246, 255))
        d.line((3 + i * 4, 17, 6 + i * 4, 17), (28, 128, 128, 255))
    return outline(im)


def mark(kind):
    im = Image.new("RGBA", (CELL, CELL))
    d = ImageDraw.Draw(im)
    if kind in ("available", "main", "star"):
        c, low = (255, 226, 40, 255), (240, 164, 12, 255)
        if kind == "main":
            c, low = (220, 120, 255, 255), (150, 50, 214, 255)
        elif kind == "star":
            c, low = (70, 230, 255, 255), (20, 140, 216, 255)
        d.polygon([(7, 2), (12, 2), (11, 11), (8, 11)], c)
        d.line((11, 3, 11, 10), low)
        d.rectangle((8, 14, 11, 17), c)
        d.line((8, 17, 11, 17), low)
    elif kind == "turn_in":
        c, low = (120, 244, 96, 255), (40, 176, 60, 255)
        d.rectangle((6, 2, 13, 4), c)
        d.rectangle((4, 4, 7, 7), c)
        d.rectangle((12, 4, 15, 8), c)
        d.rectangle((9, 8, 13, 10), c)
        d.rectangle((8, 9, 11, 12), c)
        d.line((14, 5, 15, 8), low)
        d.rectangle((8, 14, 11, 17), c)
        d.line((8, 17, 11, 17), low)
    else:
        d.polygon([(10, 2), (17, 9), (10, 16), (9, 16), (2, 9), (9, 2)], (255, 255, 255, 255))
        d.rectangle((8, 8, 11, 11), INK)
    return outline(im)


def pin():
    """Alfinete: a ponta fica no lugar marcado (MapPin.draw)."""
    im = Image.new("RGBA", (CELL, CELL))
    d = ImageDraw.Draw(im)
    d.ellipse((4, 1, 15, 12), (255, 72, 60, 255))
    d.polygon([(5, 9), (14, 9), (10, 17), (9, 17)], (255, 72, 60, 255))
    d.arc((4, 1, 15, 12), 300, 80, (186, 24, 40, 255), 2)
    d.line((14, 9, 10, 17), (186, 24, 40, 255))
    d.ellipse((7, 4, 12, 9), (255, 255, 255, 255))
    return outline(im)


def recall():
    """Casa dentro de uma volta de luz que retorna ao ponto de partida."""
    im = Image.new("RGBA", (32, 32))
    d = ImageDraw.Draw(im)
    d.ellipse((1, 1, 30, 30), (26, 58, 72, 255))
    d.ellipse((4, 4, 27, 27), (38, 92, 100, 255))
    d.arc((2, 2, 29, 29), 300, 230, (255, 212, 96, 255), 3)
    d.arc((2, 2, 29, 29), 40, 200, (232, 150, 40, 255), 2)
    d.polygon([(1, 9), (10, 9), (9, 1)], (255, 232, 140, 255))
    house = Image.new("RGBA", (32, 32))
    h = ImageDraw.Draw(house)
    h.rectangle((11, 15, 21, 23), (246, 230, 194, 255))
    h.rectangle((19, 16, 21, 23), (206, 180, 140, 255))
    h.polygon([(8, 15), (24, 15), (16, 8)], (206, 72, 44, 255))
    h.line((10, 14, 16, 8), (246, 130, 78, 255))
    h.rectangle((14, 18, 17, 23), (255, 196, 70, 255))
    outline(house)
    im.alpha_composite(house)
    return outline(im)


def dodge():
    """Pessoa inclinada saltando para o lado, com riscos de velocidade."""
    im = Image.new("RGBA", (32, 32))
    d = ImageDraw.Draw(im)
    d.ellipse((1, 1, 30, 30), (34, 52, 40, 255))
    d.ellipse((4, 4, 27, 27), (54, 86, 62, 255))
    for y, x in ((11, 5), (16, 3), (21, 6)):
        d.line((x, y, x + 5, y), (170, 214, 150, 255), 2)
    body = Image.new("RGBA", (32, 32))
    b = ImageDraw.Draw(body)
    ink = (255, 236, 176, 255)
    b.ellipse((20, 6, 25, 11), ink)
    b.line((20, 12, 15, 18), ink, 4)
    b.line((19, 13, 25, 16), ink, 2)
    b.line((15, 18, 21, 21), ink, 3)
    b.line((21, 21, 20, 26), ink, 2)
    b.line((15, 18, 11, 22), ink, 3)
    b.line((11, 22, 7, 23), ink, 2)
    im.alpha_composite(outline(body))
    return outline(im)


DRAWN = {"city": city, "port": port, "village": village, "ruin": ruin, "camp": camp, "dungeon": dungeon,
         "exit": stairs, "star": lambda: mark("star"), "main": lambda: mark("main"), "available": lambda: mark("available"), "turn_in": lambda: mark("turn_in"),
         "active": lambda: mark("active"), "pin": pin}


def main():
    sheet = Image.new("RGBA", (CELL * len(ORDER), CELL))
    for i, kind in enumerate(ORDER):
        icon = plate(*PLATES[kind]) if kind in PLATES else DRAWN[kind]()
        sheet.alpha_composite(icon, (i * CELL, 0))
    sheet.save(OUT / "map_icons.png")
    recall().save(OUT / "recall.png")
    dodge().save(OUT / "dodge.png")
    print(f"{len(ORDER)} ícones")


if __name__ == "__main__":
    main()
