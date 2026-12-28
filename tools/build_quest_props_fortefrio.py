"""Peças de Fortefrio: porta azul, camas e berços de Valgelo, cornetas, dado.

    python -B tools/build_quest_props_fortefrio.py [--preview=<arquivo.png>]

Gera assets/tiles/quest_props_fortefrio.png e .json, lidos junto com as outras
folhas (scripts/world/quest_point.gd). Primeiro quadro: como se encontra.
Segundo: usado, aberto ou resolvido.
"""
from PIL import Image

from build_furniture import flame_image, rgb
from build_quest_props import COLD, ROOT, WARM, build, stones
from voxel_art import noise, ramp

EXTRA = {"blue": "#3f74c0", "ice": "#9fd4ea", "quilt": "#b8506a", "sky": "#cfe6f2", "coal": "#352c3a"}


def dyed(draw):
    """As cores daqui somam-se às da folha comum."""
    def fn(v, on):
        for name, color in EXTRA.items():
            v.ramps[name] = ramp(color)
        return draw(v, on)
    fn.__name__ = draw.__name__
    return fn


def frost(v, x0, x1, y, z, n, seed=0):
    for i in range(n):
        x = x0 + noise(i, seed) % (x1 - x0 + 1)
        v.box(x, y, z, x, y, z + noise(i, seed, 2) % 2, "ice", 2)


def porta_azul(v, on):
    v.box(4, 12, 0, 36, 24, 1, "stone", 0, "x", 6)
    for x in (5, 32):
        v.box(x, 14, 2, x + 3, 19, 33, "bark", 0, "z")
    v.box(4, 14, 32, 36, 19, 35, "bark", 1, "x")
    frost(v, 5, 35, 19, 36, 14)
    if on:
        v.box(9, 14, 2, 31, 14, 31, "coal", -2)
        v.box(9, 19, 2, 11, 29, 30, "blue", -1, "y", 3)
        v.front(15, 28, ["#..#", ".##.", ".##.", "#..#"], {"#": ("glow", 0)})
        return {**COLD, "y": -10}
    v.box(9, 16, 2, 31, 18, 31, "blue", 0, "z", 6)
    for z in (7, 25):
        v.box(9, 19, z, 31, 19, z + 1, "iron", 0)
    v.box(13, 19, 13, 27, 19, 20, "blue", 1)
    v.ball(27, 20, 15, 1.4, 1.2, 1.4, "gold", 1)
    for x in range(10, 31, 3):
        v.front_at(x, 2 + noise(x) % 3, "ice", 2)


def cama(v, on):
    for y in (9, 28):
        v.box(11, y, 0, 13, y + 1, 9, "wood", 0)
        v.box(27, y, 0, 29, y + 1, 9, "wood", 0)
    v.box(11, 9, 5, 29, 10, 15, "wood", 0, "x", 4)
    v.box(11, 28, 4, 29, 29, 9, "wood", 1, "x", 3)
    v.box(12, 11, 3, 28, 27, 6, "bark", 0)
    v.box(12, 11, 7, 28, 27, 9, "white", 0)
    v.box(15, 12, 10, 25, 15, 11, "white", 1)
    if on:
        v.box(12, 17, 7, 28, 27, 10, "blue", 0)
        for x in range(13, 28, 4):
            v.top_at(x, 19, "white", 2)
            v.top_at(x + 1, 23, "white", 2)
        v.front(17, 8, ["#.#.#.#", ".#.#.#."], {"#": ("glow", 2)})
        return {**COLD, "radius": 70, "y": 2}
    v.box(12, 20, 7, 28, 27, 10, "sky", 0)
    frost(v, 12, 28, 24, 11, 10)
    for i in range(12):
        v.top_at(12 + noise(i, 7) % 16, 18 + noise(i, 8) % 9, "ice", 2)


def berco(v, on):
    for x in (10, 30):
        for i in range(-6, 7):
            v.box(x, 18 + i, abs(i) // 3, x + 1, 18 + i, abs(i) // 3 + 1, "bark", 1)
    v.box(10, 13, 3, 31, 24, 11, "wood", 0, "x", 4)
    v.cut(12, 15, 6, 29, 22, 11)
    v.box(10, 13, 12, 12, 24, 18, "wood", 1, "z", 3)
    v.front(18, 9, ["#.#", ".#.", "#.#"], {"#": ("gold", 1)})
    if on:
        v.box(12, 14, 9, 30, 23, 12, "blue", 0)
        v.ball(16, 18, 13, 3, 3, 2, "white", 1)
        for x in range(19, 30, 3):
            v.top_at(x, 18, "white", 2)
            v.top_at(x, 21, "gold", 1)
        return {**WARM, "radius": 60, "y": 0}
    v.box(12, 15, 5, 29, 22, 6, "ice", 0)
    frost(v, 12, 30, 24, 12, 8)
    return {**COLD, "radius": 50, "y": 0}


def mantas(v, on):
    v.box(10, 13, 0, 30, 24, 7, "wood", 0, "x", 4)
    for x in (10, 28):
        v.box(x, 13, 0, x + 2, 25, 7, "bark", 1)
    if on:
        v.cut(13, 15, 5, 27, 22, 7)
        return
    for i, mat in enumerate(("blue", "white", "quilt")):
        v.box(12 + i, 14, 8 + i * 3, 28 - i, 23, 10 + i * 3, mat, 0)
        v.box(12 + i, 23, 8 + i * 3, 28 - i, 23, 8 + i * 3, mat, -2)


def persiana(v, on):
    v.box(6, 15, 0, 34, 20, 6, "stone", 0, "x", 6)
    for x in (6, 32):
        v.box(x, 15, 7, x + 2, 20, 33, "stone", 0)
    v.box(6, 15, 31, 34, 20, 34, "stone", 1)
    if on:
        glass = Image.new("RGBA", (22, 23), (0, 0, 0, 0))
        for y in range(23):
            for x in range(22):
                near = 1 - min(1, ((x - 11) ** 2 + (y - 15) ** 2) ** .5 / 17)
                tone = "fff6cf" if near > .72 else "ffd98a" if near > .48 else "f0a86e" if near > .28 else "a988b8"
                glass.putpixel((x, y), (*rgb(tone), 255))
        v.board(20, 19, 8, glass)
        for x in (7, 31):
            v.box(x, 21, 8, x + 2, 27, 30, "blue", 0, "z", 3)
        return {**WARM, "radius": 130, "y": -8}
    v.box(9, 17, 7, 31, 18, 30, "blue", 0, "x", 4)
    v.box(20, 19, 7, 20, 19, 30, "blue", -3)
    v.box(17, 20, 17, 23, 20, 18, "iron", 0)


def elo_gelo(v, on):
    stones(v, [(11, 22, 3), (29, 22, 3), (20, 24, 3)], "ice")
    if on:
        for i in range(9):
            v.ball(11 + noise(i, 1) % 19, 15 + noise(i, 2) % 9, 1, 2.4, 2, 1.8, "ice", i % 3)
        return
    for k in range(3):
        cz = 7 + k * 9
        for x in range(12, 29):
            for z in range(cz - 6, cz + 7):
                d = (((x - 20) / 6.5) ** 2 + ((z - cz) / 5.4) ** 2) ** .5
                if .62 <= d <= 1.04:
                    v.box(x, 17 + k % 2, z, x, 19 + k % 2, z, "ice", 1 if d < .85 else 0)
    return {**COLD, "radius": 80, "y": -8}


def brasas(v, on):
    v.cyl(20, 18, 0, 3, 6, "bark", 0, r1=8)
    v.cyl(20, 18, 4, 11, 8.6, "bronze", 0, r1=7.4, bands={7: ("bark", 0), 8: ("bark", 1)}, cap="ash")
    for s in (-1, 1):
        for i in range(4):
            v.box(20 + s * (8 + i % 2), 18, 6 + i, 20 + s * (9 + i % 2), 19, 6 + i, "bronze", -1)
    for i in range(12):
        x, y = 15 + noise(i, 3) % 10, 15 + noise(i, 4) % 6
        v.ball(x, y, 12, 1.5, 1.4, 1.2, "fire" if on or i % 4 == 0 else "ash", noise(i) % 3 - (1 if on else 3))
    if on:
        v.board(20, 20, 12, flame_image(2, 7, 7))
        return {**WARM, "radius": 100, "y": 0}
    return {**WARM, "radius": 45, "y": 0}


def horn(v, x, y, z, mat="bone"):
    for i in range(15):
        r = 1.2 + i * .22
        v.ball(x + i, y, z + round((i / 5) ** 2), r, r, r, mat, 0 if i % 5 else -2)
    v.ball(x + 15, y, z + 9, 2.6, 2.4, 3.4, "coal", 0)


def corneta(v, on):
    stones(v, [(12, 21, 3), (28, 20, 4)])
    v.box(20, 14, 0, 22, 16, 30, "bark", 0, "z")
    v.box(13, 14, 27, 29, 16, 29, "bark", 1, "x")
    if on:
        horn(v, 11, 24, 2)
        return
    v.box(19, 17, 17, 19, 17, 27, "rope", 0)
    horn(v, 12, 18, 12)


def suporte_gelo(v, on):
    stones(v, [(11, 21, 4), (29, 20, 4), (20, 24, 3)], "ice")
    if on:
        v.cyl(20, 17, 0, 6, 7, "ice", 0, r1=5)
        for i in range(7):
            v.ball(9 + noise(i, 5) % 23, 21 + noise(i, 6) % 6, 1, 2.2, 1.8, 1.8, "ice", i % 3)
        horn(v, 13, 27, 1)
        return
    v.cyl(20, 17, 0, 10, 8, "ice", 0, r1=6)
    v.cyl(20, 17, 11, 22, 6, "ice", 0, r1=5)
    v.cyl(20, 17, 23, 36, 5, "ice", 1, r1=8)
    for i in range(7):
        v.box(13 + i * 2, 21, 34 - noise(i) % 6, 13 + i * 2, 21, 36, "ice", 2)
    horn(v, 12, 24, 13)
    return {**COLD, "radius": 80, "y": -8}


def dado(v, on):
    v.box(9, 14, 0, 31, 25, 0, "red" if on else "ash", 0)
    for x, y in ((11, 14), (21, 19)) if on else ((16, 17),):
        v.box(x, y, 1, x + 7, y + 4, 7, "bone", 1)
        for dx in (2, 5):
            for d in (0, 2, 4):
                v.box(x + dx, y + 4, 2 + d, x + dx, y + 4, 2 + d, "black", 0)
                v.top_at(x + dx, y + d, "black", 0)


def fivela(v, on):
    """Sentinela perdido: elmo e escudo na neve; a fivela devolve o fogo."""
    v.ball(20, 19, 0, 12, 7, 4, "white", 1, half=True)
    v.ball(13, 17, 6, 4.4, 4, 4.6, "iron", 0)
    v.box(10, 20, 4, 16, 21, 5, "black", 0)
    v.cyl(26, 18, 3, 4, 6, "blue", 0, ry=4.6)
    v.ball(26, 18, 5, 1.6, 1.4, 1, "gold", 1)
    v.box(17, 22, 3, 23, 23, 5, "bark", 0)
    v.box(18, 24, 2, 22, 24, 6, "gold", 2 if on else 1)
    v.box(19, 24, 3, 21, 24, 5, "bark", -1)
    if on:
        v.board(20, 25, 4, flame_image(3, 5, 6))
        return {**WARM, "radius": 100, "y": 4}
    return {**WARM, "radius": 55, "y": 4}


def sopro(v, on):
    """O fio branco que sai da corneta de barro e mostra a corrente de ar."""
    v.vox[20, 18, 0] = ("white", 0, None)
    im = Image.new("RGBA", (30, 16), (0, 0, 0, 0))
    curls = ["....................####......", "..................##....##....", ".................#........#...",
             ".................#...###..#...", "..................#.....#.#...", "...................#####..#...",
             "##.......................##...", "..####..............#####.....", "......##############..........",
             "..............................", "...####...........####........", "########################.....",
             "...................##...##....", "....................##..##....", ".....................####.....", ""]
    for y, row in enumerate(curls):
        for x, ch in enumerate(row):
            if ch == "#":
                im.putpixel((x, y), (235, 248, 255, 255 if (x + y) % 5 else 170))
    v.board(20, 19, 4, im)


def carvao(v, on):
    for i in range(3):
        v.box(9, 16 + i * 4, 0, 31, 16 + i * 4, 0, "coal", 0) if i != 1 else None
    for i in range(11):
        v.box(10 + i, 14 + i, 0, 12 + i, 14 + i, 0, "coal", 0)
        v.box(28 - i, 14 + i, 0, 30 - i, 14 + i, 0, "coal", 0)
    v.roll(24, 29, 27, 1, 1, 1, "coal", -1)


def relogio(v, on):
    v.box(12, 13, 0, 28, 22, 3, "bark", 0)
    v.box(13, 14, 4, 27, 21, 32, "wood", 0, "z", 4)
    v.box(11, 13, 33, 29, 22, 36, "bark", 1)
    v.front(16, 31, ["..#####..", ".#wwwww#.", "#wwwbwww#", "#wwwbwww#", "#wwwbbbw#", "#wwwwwww#", "#wwwwwww#", ".#wwwww#.", "..#####.."],
            {"#": ("gold", 0), "w": ("white", 2), "b": ("black", 0)})
    v.front(17, 19, ["ccccccc"] * 14, {"c": ("coal", 0)})
    swing = 18 if not on else 22
    for z in range(9, 20):
        v.front_at(20 + round((swing - 20) * (19 - z) / 10), z, "gold", 0)
    v.front(swing - 1, 9, ["###", "###", "###"], {"#": ("gold", 2)})
    if on:
        v.front(16, 31, ["", "", "...b.....", "...b.b...", "...bbb..."], {"b": ("red", 0)})


def lousa(v, on):
    v.box(10, 17, 0, 11, 18, 26, "bark", 0, "z")
    v.box(29, 17, 0, 30, 18, 26, "bark", 0, "z")
    v.box(8, 18, 8, 32, 19, 27, "wood", 0, "x")
    v.box(10, 20, 10, 30, 20, 25, "coal", 0)
    rows = ["#.#..###.#.#", "............", "##.###..##..", "............", "#..#.###....", "............", "###.#..#.##."]
    v.front(12, 23, rows, {"#": ("white", 1)})
    if on:
        v.box(24, 21, 7, 28, 21, 7, "white", 1)


KINDS = {f.__name__: dyed(f) for f in (
    porta_azul, cama, berco, mantas, persiana, elo_gelo, brasas, corneta, suporte_gelo,
    dado, fivela, sopro, carvao, relogio, lousa)}

if __name__ == "__main__":
    build(KINDS, ROOT / "assets/tiles/quest_props_fortefrio", "build_quest_props_fortefrio.py")
