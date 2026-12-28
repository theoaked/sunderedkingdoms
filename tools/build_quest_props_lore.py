"""Peças de lore e dos finais: livros, placas, cordas de nós, louça, portas.

    python -B tools/build_quest_props_lore.py [--preview=<arquivo.png>]

Gera assets/tiles/quest_props_lore.png e .json, lidos junto com quest_props.
Primeiro quadro: como se encontra. Segundo: usado, aberto ou resolvido.
"""
from build_quest_props import COLD, ROOT, WARM, build, stones
from build_furniture import flame_image


def desk(v, z=11):
    v.box(9, 12, z - 1, 31, 24, z, "wood", 1, "x", 4)
    for x in (10, 29):
        for y in (13, 22):
            v.box(x, y, 0, x + 1, y + 1, z - 2, "bark", 0)


def lines(v, x, y, w, rows, gap=2):
    for r in range(rows):
        for i in range(w - (r * 3) % 4):
            if (i + r) % 5 != 4:
                v.top_at(x + i, y + r * gap, "ink", 0)


def tablet(v, on):
    stones(v, [(10, 22, 3), (31, 21, 3)], "dark")
    v.box(11, 15, 0, 29, 19, 20, "stone", 0)
    v.box(12, 15, 21, 28, 19, 21, "stone", 1)
    for r in range(6):
        for i in range(13 - r % 3 * 2):
            if (i + r) % 5 != 3:
                v.front_at(14 + i, 17 - r * 2, "dark" if not on else "gold", -2 if not on else 1)
    for x in range(11, 29, 4):
        v.front_at(x, 1 + x % 3, "moss", 0)


def book(v, on):
    v.box(17, 15, 0, 23, 20, 3, "bark", 0)
    v.cyl(20, 18, 4, 12, 2, "bark", 1)
    v.box(11, 13, 13, 29, 23, 14, "wood", 0, "x")
    if not on:
        v.box(14, 14, 15, 26, 22, 17, "red", 0)
        v.box(14, 22, 16, 26, 22, 16, "paper", 1)
        v.box(19, 17, 17, 21, 19, 17, "gold", 1)
        return
    v.box(12, 14, 15, 19, 22, 16, "paper", 1)
    v.box(21, 14, 15, 28, 22, 16, "paper", 1)
    for r in range(4):
        for i in range(5):
            v.top_at(13 + i, 15 + r * 2, "ink", 0)
            v.top_at(22 + i, 15 + r * 2, "ink", 0)


def notice(v, on):
    v.box(19, 17, 0, 21, 18, 30, "bark", 0, "z")
    v.box(11, 17, 13, 30, 18, 29, "wood", 0, "x", 4)
    sheets = [(12, 17, 8, 11, "paper"), (21, 15, 8, 9, "white")]
    for x, z, w, h, mat in sheets:
        v.box(x, 19, z, x + w - 1, 19, z + h - 1, mat, 1)
        for r in range(h // 2 - 1):
            for i in range(w - 3 - r % 2):
                v.front_at(x + 1 + i, z + h - 3 - r * 2, "ink", 0)
        v.front_at(x + w // 2, z + h - 1, "red", 2)
    if on:
        v.box(14, 20, 15, 17, 20, 18, "red", 1)


def knots(v, on):
    v.box(9, 17, 0, 10, 18, 26, "bark", 0, "z")
    v.box(30, 17, 0, 31, 18, 26, "bark", 0, "z")
    v.box(8, 17, 26, 32, 18, 27, "wood", 0, "x")
    for i, x in enumerate((13, 17, 21, 25, 28)):
        drop = 6 + (i * 5) % 9
        for z in range(drop, 26):
            v.box(x, 18, z, x, 18, z, "rope", z % 2)
        for k in range(2 + i % 3):
            v.ball(x, 18, drop + 1 + k * 5, 1.7, 1.5, 1.5, "gold" if on and k == 0 else "rope", 1)


def cups(v, on):
    desk(v)
    for i, x in enumerate((13, 20, 27)):
        v.cyl(x, 16, 12, 16, 1.7, "gold", 0, r1=2.3, cap="black" if not on else "sea")
    v.cyl(20, 21, 12, 14, 4, "bronze", 0, r1=5.4, ry=2, cap="sea" if on else "black")


def plates(v, on):
    desk(v)
    for x, y in ((14, 16), (26, 16), (20, 21)):
        v.cyl(x, y, 12, 12, 3.6, "white", 1, ry=2.4)
        if on:
            v.ball(x, y, 13, 2, 1.4, 1.2, "wood", 1)
        else:
            v.top_at(x - 1, y, "dark", 0)
            v.top_at(x, y, "dark", 0)
            v.top_at(x + 1, y + 1, "dark", 0)


def toy(v, on):
    stones(v, [(11, 23, 2), (30, 22, 2)])
    for x in range(12, 28):
        for z in range(0, 15):
            d = ((x - 19.5) ** 2 + (z - 7) ** 2) ** .5
            if 5.2 <= d <= 7.2 or d <= 1.6 or (d < 6 and (abs(x - 19.5) < 1 or z == 7)):
                v.box(x, 18, z, x, 20, z, "wood", 1 if d > 5 else 0)
    if on:
        for z in range(9, 13):
            v.box(24, 21, z, 25, 21, z, "cloth", 1)


def letters(v, on):
    desk(v)
    for i, (x, y) in enumerate(((11, 14), (18, 13), (24, 15), (14, 19), (22, 20))):
        v.box(x, y, 12, x + 6, y + 3, 12 + i % 2, "paper", 1 if i % 2 else 0)
        v.top_at(x + 3, y + 1, "red" if not on else "ink", 1)
    if on:
        v.cyl(29, 14, 12, 16, 1.3, "white", 1)
        v.board(29, 15, 17, flame_image(1, 5, 7))
        return {**WARM, "radius": 60, "y": -4}


def scale(v, on):
    v.box(14, 15, 0, 26, 21, 2, "dark", 0)
    v.cyl(20, 18, 3, 26, 1.2, "bronze", 0)
    tilt = 0 if on else 4
    for i in range(-9, 10):
        z = 25 + round(-i * tilt / 9)
        v.box(20 + i, 18, z, 20 + i, 18, z, "gold", 0)
    for side in (-1, 1):
        top = 25 - side * tilt
        for z in range(top - 9, top):
            v.box(20 + side * 9, 18, z, 20 + side * 9, 18, z, "rope", 0)
        v.cyl(20 + side * 9, 18, top - 11, top - 10, 3, "gold", 0, r1=4)


def gate(v, on):
    for x in (4, 34):
        v.box(x, 14, 0, x + 2, 20, 30, "dark", 0)
    if on:
        for x in (7, 9, 31, 33):
            v.box(x, 21, 2, x, 27, 26, "iron", 0)
        return
    for z in (4, 15, 26):
        v.box(7, 17, z, 33, 17, z + 1, "iron", -1)
    for x in range(8, 34, 4):
        v.box(x, 17, 0, x + 1, 18, 29, "iron", 1)
    v.box(18, 19, 11, 23, 19, 16, "gold", 0)
    v.front_at(20, 13, "black", 0)


def door(v, on):
    for x in (4, 34):
        v.box(x, 14, 0, x + 2, 19, 31, "bark", 0, "z")
    v.box(4, 14, 30, 36, 19, 32, "bark", 1, "x")
    if on:
        v.box(7, 19, 0, 9, 29, 29, "wood", -1, "y", 3)
        return
    v.box(7, 16, 0, 33, 18, 29, "wood", 0, "z", 5)
    for z in (6, 22):
        v.box(7, 19, z, 33, 19, z + 1, "iron", 0)
    v.ball(29, 19, 14, 1.4, 1.2, 1.4, "gold", 1)


def lever(v, on):
    v.box(14, 14, 0, 26, 21, 5, "stone", 0)
    v.box(17, 16, 6, 23, 19, 6, "iron", 0)
    lean = 7 if on else -7
    for i in range(17):
        x = 20 + round(lean * i / 16)
        v.box(x, 17, 6 + i, x + 1, 18, 6 + i, "wood", 0)
    v.ball(20 + lean, 17.5, 24, 2.2, 2, 2.2, "red", 1)


def seat(v, on):
    v.box(11, 12, 0, 29, 24, 2, "stone", 0)
    v.box(14, 14, 3, 26, 22, 11, "wood", 0, "x", 4)
    v.box(14, 13, 12, 26, 14, 30, "wood", -1, "z", 4)
    v.box(13, 13, 31, 27, 14, 32, "gold", 0)
    v.box(15, 15, 12, 25, 21, 12, "red" if on else "dark", 1)
    if on:
        v.ball(20, 15, 33, 2, 1.5, 2, "gold", 2)


def sacks(v, on):
    for x, y, r, h in ((14, 16, 5, 7), (25, 15, 5.5, 8), (19, 22, 5, 6)):
        v.ball(x, y, h * .5, r, r * .8, h, "rope", 0, half=False)
        v.cyl(x, y, h * 1.4, h * 1.4 + 2, 1.6, "bark", 0)
    if on:
        for i in range(24):
            v.top_at(9 + i, 25 + i * 7 % 3, "gold", i % 3)


def candles(v, on):
    v.box(10, 14, 0, 30, 22, 2, "dark", 0)
    out = None
    for i, (x, h) in enumerate(((12, 6), (16, 9), (20, 12), (24, 8), (28, 5))):
        v.cyl(x, 18, 3, 3 + h, 1.5, "white", i % 2)
        if on:
            v.board(x, 19, 4 + h, flame_image(i % 4, 5, 7))
            out = {**WARM, "radius": 95, "y": -8}
    return out


def oven(v, on):
    v.box(9, 11, 0, 31, 24, 12, "stone", 0, "x", 5)
    v.roll(9, 31, 17.5, 12, 7, 9, "stone", 0, half=True)
    v.box(15, 23, 3, 25, 24, 12, "black", 0)
    v.box(24, 13, 18, 28, 17, 30, "dark", 0)
    if on:
        v.board(20, 25, 3, flame_image(2, 11, 10))
        return {**WARM, "y": -4}


def idol(v, on):
    v.box(12, 13, 0, 28, 23, 5, "stone", -1)
    v.cyl(20, 18, 6, 20, 5, "stone", 0, r1=4)
    v.ball(20, 18, 26, 5, 4.4, 6, "stone", 1)
    if on:
        v.front(17, 25, ["#...#", ".....", "..#..", ".###."], {"#": ("dark", -2)})
        return
    # O rosto foi raspado.
    for i in range(6):
        v.front_at(16 + i, 24 + i % 4, "dark", -1)
        v.front_at(17 + i, 27 - i % 3, "dark", 0)


def bones(v, on):
    v.box(9, 13, 0, 31, 25, 0, "earth", -1)
    if on:
        v.box(11, 14, 1, 29, 24, 2, "white", 0)
        v.box(18, 14, 3, 21, 24, 3, "red", 0)
        return
    v.ball(14, 17, 3, 3.4, 3, 3.2, "bone", 0)
    v.front_at(13, 3, "black", 0)
    v.front_at(15, 3, "black", 0)
    for i, y in enumerate((16, 19, 22)):
        v.roll(19, 28 - i, y, 1.4, 1.1, 1.1, "bone", 1 - i % 2)


def basin(v, on):
    v.cyl(20, 18, 0, 6, 4, "stone", -1, r1=3)
    v.cyl(20, 18, 7, 12, 5, "stone", 0, r1=10, ry=3.6, cap="stone")
    v.cyl(20, 18, 12, 12, 8.4, "sea" if on else "dark", 0 if on else -2, ry=5.6)
    if on:
        v.top_at(17, 17, "white", 2)
        v.top_at(18, 17, "white", 1)
        return {**COLD, "radius": 60, "y": -2}


KINDS = {f.__name__: f for f in (
    tablet, book, notice, knots, cups, plates, toy, letters, scale, gate, door, lever,
    seat, sacks, candles, oven, idol, bones, basin)}

if __name__ == "__main__":
    build(KINDS, ROOT / "assets/tiles/quest_props_lore", "build_quest_props_lore.py")
