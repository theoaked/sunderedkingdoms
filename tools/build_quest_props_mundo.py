"""Peças de lore da estrada, das tribos e dos deuses.

    python -B tools/build_quest_props_mundo.py [--preview=<arquivo.png>]

Gera assets/tiles/quest_props_mundo.png e .json, lidos junto com quest_props.
Primeiro quadro: como se encontra. Segundo: depois de usado.
"""
from build_quest_props import ROOT, WARM, build, stones
from voxel_art import noise


def hollow(v, on):
    for i, (x, y) in enumerate(((9, 21), (31, 20), (13, 25), (28, 25))):
        v.roll(min(x, 20), max(x, 20), y, 1.6, 2, 1.8, "bark", -1, grain=True)
    v.cyl(20, 17, 0, 6, 10, "bark", 0, r1=8, ry=6.5)
    v.cyl(20, 17, 7, 27, 8, "bark", 0, r1=7, ry=5.5, cap="wood")
    for z in range(2, 27):
        for x in range(12, 29, 3):
            if noise(x, z // 4) % 3 == 0:
                v.front_at(x, z, "bark", -2)
    for z in range(3, 19):
        half = 4 if z < 15 else 18 - z
        for x in range(20 - half, 21 + half):
            v.front_at(x, z, "black", -1 if not on else 0)
    # Entrada varrida, marcas de quem bate e folhas novas no topo.
    for z in (12, 14):
        v.front_at(27, z, "paper", 0)
    for x, y, z, r in ((13, 14, 29, 4), (27, 15, 30, 5)):
        v.ball(x, y, z, r, r * .8, r * .7, "leaf", noise(x, z) % 2 - 1)
    for x in (13, 15, 25):
        v.front_at(x, noise(x) % 7, "moss", 0)
    if on:
        for x, z in ((18, 8), (22, 8), (18, 9), (22, 9)):
            v.front_at(x, z, "gold", 3)


def nine_altar(v, on):
    v.cyl(20, 18, 0, 2, 14, "dark", 0, ry=8.5)
    v.cyl(20, 18, 3, 13, 11, "stone", -1, ry=6.6)
    v.cyl(20, 18, 14, 17, 13, "stone", 1, ry=8)
    signs = {10: "iron", 14: "gold", 18: "ash", 22: "red", 26: "sea"}
    for x, mat in signs.items():
        for z in (7, 8, 9):
            v.front_at(x, z, mat, 1)
        v.front_at(x + 1, 8, mat, 0)
    # A face sem sinal: picada, sem musgo, mais clara.
    for z in range(4, 13):
        for x in (29, 30):
            v.front_at(x, z, "white", -1 - noise(x, z) % 3)
    for x in range(9, 27, 2):
        v.front_at(x, 13 - noise(x) % 2, "moss", 0)
        if x % 4 == 1:
            v.front_at(x, 3, "moss", -1)
    # Um sinal por lado, em cima também. O nono ficou só o buraco.
    for i, (x, y) in enumerate(((10, 17), (13, 14), (18, 12), (23, 12), (28, 14), (30, 18), (26, 22), (20, 24), (13, 22))):
        v.box(x, y, 17, x + 1, y + 1, 17, ("iron", "gold", "ash", "red", "sea", "leaf", "ink", "bone", "white")[i], 0 if i < 8 else 2)
    v.box(17, 16, 18, 22, 20, 18, "cloth", 0)
    if on:
        v.box(24, 17, 18, 25, 18, 20, "white", 0)


def shovels(v, on):
    v.box(6, 17, 0, 34, 23, 1, "earth", 0, "x")
    for i, x in enumerate((8, 13, 18, 23, 28, 33)):
        top = 22 + noise(i, 3) % 5
        v.box(x, 19 - i % 2, 1, x, 19 - i % 2, top, "wood" if i < 5 else "bark", i % 2 + 1)
        v.box(x - 1, 19 - i % 2, top, x + 1, 19 - i % 2, top + 1, "bark", 2)
    v.ball(33, 22, 2, 2, 1.8, 1.5, "bloom", 1)
    v.ball(30, 23, 2, 1.5, 1.4, 1.2, "white", 1)


def bench(v, on):
    v.box(5, 14, 7, 35, 22, 9, "wood", 0, "x", 4)
    for x in (8, 29):
        v.box(x, 15, 0, x + 3, 21, 6, "stone", 0)
    v.box(5, 12, 10, 35, 13, 17, "wood", -1, "x", 4)
    for x in range(9, 32, 4):
        for k in range(2 + x % 3):
            v.front_at(x + k, 12 + x % 2, "bark", -2)
    if on:
        v.box(24, 16, 10, 29, 20, 11, "cloth", 0)


def hat_tree(v, on):
    v.ball(20, 18, 0, 8, 5.5, 3, "earth", 0, half=True)
    v.cyl(17, 18, 2, 15, 1.2, "bark", 1)
    for x, y, z, r in ((17, 18, 19, 5.5), (12, 18, 16, 3.6), (20, 19, 15, 3.4)):
        v.ball(x, y, z, r, r * .8, r * .8, "leaf", noise(x, z) % 2)
    v.cyl(28, 19, 1, 25, 1, "wood", 1)
    v.cyl(28, 19, 24, 25, 6, "rope", 0, ry=4)
    v.ball(28, 19, 26, 3.4, 2.8, 3.4, "rope", 1, half=True)
    for x in range(25, 32):
        v.front_at(x, 26, "red", 0)


def anvil(v, on):
    v.cyl(20, 18, 0, 8, 7, "bark", 0, cap="wood", ry=5)
    v.box(14, 15, 9, 26, 21, 11, "iron", -1)
    v.box(16, 16, 12, 24, 20, 14, "iron", 0)
    v.box(10, 14, 15, 29, 22, 18, "iron", 1)
    v.roll(5, 11, 18, 17, 2.4, 1.8, "iron", 0)
    v.box(17, 16, 18, 23, 20, 18, "dark", -1)
    # A venda de pano, pendurada no chifre.
    for z in range(7, 19):
        v.box(8, 20, z, 10, 20, z, "cloth", z % 3 - 1)
    v.roll(24, 34, 24, 1.4, 1.2, 1.2, "iron", 1)


def hopscotch(v, on):
    for i, (x, y) in enumerate(((3, 17), (9, 13), (9, 21), (15, 17), (21, 13), (21, 21), (27, 17), (33, 13), (33, 21))):
        last = i == 8
        for dx in range(6):
            for dy in range(6):
                if dx in (0, 5) or dy in (0, 5):
                    v.box(x + dx, y + dy, 0, x + dx, y + dy, 0, "white" if not last else "red", 0)
        if not last:
            v.box(x + 2, y + 2, 0, x + 3, y + 3, 0, "paper", -1)
    # Boneco de pano.
    v.box(28, 17, 1, 31, 20, 3, "cloth", 0)
    v.ball(29.5, 16, 4, 2, 1.8, 2, "paper", 1)


def needle(v, on):
    v.box(10, 13, 0, 30, 24, 9, "wood", 0, "x", 5)
    v.cyl(20, 18, 10, 11, 8, "gold", 0, ry=5.2, cap="black")
    for i in range(-6, 7):
        v.box(20 + i, 18 + i // 3, 12, 20 + i, 18 + i // 3, 12, "red" if i > 0 else "white", 1)
    v.ball(33, 22, 1, 3, 2.4, 2.4, "crystal", 1)


def tally(v, on):
    v.cyl(20, 18, 0, 30, 5, "bark", 0, r1=4.4, cap="wood", ry=4)
    for i, z in enumerate(range(4, 28, 4)):
        for x in range(16, 20):
            v.front_at(x, z + (x - 16) // 2, "paper", 0)
        for x in range(22, 26):
            v.front_at(x, z + (25 - x) // 2, "red" if i % 2 else "paper", 0)
    v.box(9, 18, 20, 31, 18, 21, "wood", 0, "x")
    for x in (10, 13):
        v.box(x, 19, 11, x + 1, 19, 16, "iron", 1)
        v.box(x, 19, 17, x + 1, 19, 19, "bark", 1)
    v.box(9, 20, 16, 15, 20, 16, "rope", 0)


def spear(v, on):
    stones(v, [(16, 20, 3), (22, 21, 3), (25, 18, 2)], "dark")
    v.cyl(20, 18, 0, 32, 1.1, "wood", 0)
    for z in range(33, 40):
        w = 2.4 - abs(z - 35) * .5
        v.box(20 - w, 18, z, 20 + w, 18, z, "iron", 1)
    v.box(18, 19, 29, 22, 20, 31, "red", 1)
    for i in range(12):
        v.box(23 + i // 2, 19, 29 - i, 24 + i // 2, 19, 29 - i, "red", i % 3 - 1)


KINDS = {f.__name__: f for f in (hollow, nine_altar, shovels, bench, hat_tree, anvil, hopscotch, needle, tally, spear)}

if __name__ == "__main__":
    build(KINDS, ROOT / "assets/tiles/quest_props_mundo", "build_quest_props_mundo.py")
