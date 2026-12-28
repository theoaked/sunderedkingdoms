"""Peças dos finais do Bastião: carroça, marco, apito, postigo, lousa, talhas.

    python -B tools/build_quest_props_bastiao.py [--preview=<arquivo.png>]

Gera assets/tiles/quest_props_bastiao.png e .json, lidos junto com quest_props.
Primeiro quadro: como se encontra. Segundo: usado, aberto ou resolvido.
"""
from math import cos, sin, tau

from build_quest_props import ROOT, WARM, build, stones
from build_furniture import flame_image


def wheel(v, cx, y, cz, r, mat="red"):
    """Roda em pé, de frente para quem olha."""
    n = int(r) + 1
    for x in range(-n, n + 1):
        for z in range(-n, n + 1):
            d = (x * x + z * z) ** .5
            if r - 1.6 <= d <= r + .2 or d <= 1.4:
                v.box(cx + x, y, cz + z, cx + x, y + 1, cz + z, mat, 1 if d > 2 else 0)
            elif d < r and (x == 0 or z == 0):
                v.box(cx + x, y, cz + z, cx + x, y, cz + z, "wood", 0)


def b_cart(v, on):
    v.box(8, 9, 6, 31, 20, 7, "wood", 0, "x", 4)
    v.box(8, 9, 8, 31, 10, 11, "wood", 0, "x", 4)
    v.box(8, 9, 8, 9, 20, 11, "wood", 1)
    v.box(30, 9, 8, 31, 20, 11, "wood", 1)
    for x in range(10, 30, 6):
        v.box(x, 9, 8, x, 9, 21, "bark", 0)
    v.roll(9, 30, 15, 13, 6.5, 9, "white", 0, half=True) if not on else v.box(12, 12, 8, 18, 17, 13, "paper", 0)
    wheel(v, 13, 21, 6, 5.5)
    if not on:
        wheel(v, 27, 21, 6, 5.5)
    else:
        v.box(26, 20, 0, 28, 22, 5, "stone", 0)
        v.ball(24, 15, 10, 3.4, 2.4, 2.4, "wood", 2)


def b_marco(v, on):
    stones(v, [(11, 22, 3), (30, 21, 3), (15, 24, 2)], "dark")
    if on:
        v.box(9, 14, 0, 30, 21, 5, "stone", 0)
        v.box(24, 15, 6, 29, 20, 8, "stone", 1)
        for i in range(8):
            v.front_at(12 + i, 2 + i % 3, "dark", -1)
        for i in range(5):
            v.top_at(12 + i * 2, 16 + i % 2, "moss", 0)
        return
    for z in range(24):
        half = 7.5 if z < 18 else 7.5 - (z - 17) * .9
        v.box(20 - half, 14, z, 20 + half, 20, z, "stone", 0 if (z // 6) % 2 else -1)
    # A carroça virando para o desvio.
    v.front(15, 15, ["......##", ".....##.", "######..", "#....#..", "######..", ".#..#..."], {"#": ("red", 1)})
    for x in range(13, 28, 5):
        v.front_at(x, 1 + x % 3, "moss", 0)


def b_turn(v, on):
    """Marco que gira: a carroça desenhada muda de lado."""
    stones(v, [(11, 22, 3), (30, 21, 3)], "dark")
    v.cyl(20, 18, 0, 3, 10, "dark", 0, ry=6)
    for z in range(4, 27):
        half = 7.5 if z < 21 else 7.5 - (z - 20) * .9
        v.box(20 - half, 15, z, 20 + half, 20, z, "stone", 0 if (z // 6) % 2 else -1)
    art = ["......##", ".....##.", "######..", "#....#..", "######..", ".#..#..."]
    v.front(15, 18, [r[::-1] for r in art] if not on else art, {"#": ("gold", 2) if on else ("red", 1)})
    for x in range(13, 28, 5):
        v.front_at(x, 5 + x % 3, "moss", 0)


def b_wheel(v, on):
    """Tronco de carvalho com uma roda vermelha presa na casca."""
    for z in range(30):
        r = 10.5 - min(z, 8) * .35
        v.cyl(20, 15, z, z, r, "bark", 0 if (z // 3) % 2 else -1, ry=r * .7)
    for x, y in ((9, 22), (30, 22), (20, 25), (13, 24)):
        v.ball(x, y, 1, 4, 2.4, 2.4, "bark", 0)
    for x, z in ((12, 20), (27, 26), (24, 5), (14, 9)):
        v.front_at(x, z, "moss", 1)
    if on:
        wheel(v, 20, 23, 14, 7)
        v.box(20, 24, 14, 20, 25, 14, "gold", 2)
    else:
        for i in range(9):
            v.front_at(14 + i, 14 + (i * 5) % 3, "red", 0)


def b_whistle(v, on):
    v.box(19, 17, 0, 21, 19, 22, "bark", 0, "z")
    v.box(15, 17, 23, 25, 20, 24, "wood", 0, "x")
    v.roll(12, 24, 20, 20, 2.2, 2.2, "bronze", 1)
    v.cyl(26, 20, 20, 20, 2, "bronze", 0)
    v.box(11, 19, 19, 12, 21, 21, "black", 0)
    if on:
        v.box(9, 18, 17, 17, 22, 23, "cloth", 0)
        v.box(12, 22, 15, 14, 22, 17, "rope", 1)


def b_hatch(v, on):
    v.box(7, 14, 0, 33, 17, 27, "dark", 0)
    for z in range(0, 27, 7):
        for x in range(7 + (z // 7 % 2) * 4, 33, 9):
            v.front_at(x, z + 3, "stone", 0)
    v.box(12, 17, 6, 28, 18, 21, "bark", 0)
    if on:
        v.box(13, 18, 7, 27, 19, 20, "wood", 0, "z", 5)
        v.box(12, 20, 12, 28, 20, 14, "iron", 1)
        return
    v.box(14, 18, 8, 26, 18, 19, "black", -1)
    for x in (17, 23):
        v.front_at(x, 13, "fire", 7)
        v.front_at(x + 1, 13, "fire", 5)
    v.box(28, 18, 7, 29, 24, 20, "wood", 0, "z")


def b_slate(v, on):
    v.box(10, 17, 0, 11, 18, 26, "bark", 0, "z")
    v.box(29, 17, 0, 30, 18, 26, "bark", 0, "z")
    v.box(9, 17, 9, 31, 19, 27, "wood", 0, "x")
    v.box(11, 19, 11, 29, 19, 25, "black", 0)
    for r, w in enumerate((12, 9, 13, 7)):
        for i in range(w):
            if (i + r) % 5 != 3:
                v.front_at(13 + i, 23 - r * 3, "white", -1 if r % 2 else 1)
    if on:
        for i in range(9):
            v.front_at(13 + i, 13, "red", 2)


def b_talhas(v, on):
    v.box(9, 13, 0, 31, 24, 1, "bark", 0)
    v.box(9, 13, 2, 31, 14, 9, "wood", 0, "x")
    v.box(9, 23, 2, 31, 24, 9, "wood", 0, "x")
    v.box(9, 13, 2, 10, 24, 9, "wood", 1)
    v.box(30, 13, 2, 31, 24, 9, "wood", 1)
    for i, x in enumerate(range(12, 29, 3)):
        top = 13 + (i * 5) % 6
        v.box(x, 16 + i % 3 * 2, 2, x + 1, 17 + i % 3 * 2, top, "paper" if i % 2 else "rope", 0)
        v.box(x, 16 + i % 3 * 2, top - 3, x + 1, 17 + i % 3 * 2, top - 3, "ink", 0)
    if on:
        v.box(17, 21, 3, 22, 22, 17, "white", 0)
        v.box(17, 21, 10, 22, 22, 10, "red", 1)


def b_stump(v, on):
    v.cyl(20, 18, 0, 8, 11, "bark", 0, r1=9.5, ry=7, cap="paper")
    for x, y in ((9, 21), (31, 20), (22, 25)):
        v.ball(x, y, 1, 4, 2.4, 2.2, "bark", 0)
    for k in range(4):
        r = 1.5 + k * 2.1
        for i in range(44):
            v.top_at(round(20 + r * cos(i / 44 * tau)), round(18 + r * .68 * sin(i / 44 * tau)), "wood", k % 2)
    if on:
        for x in range(12, 28):
            v.top_at(x, 18, "red", 1)


def b_branch(v, on):
    """Jarra com o galho verde das audiências."""
    v.box(10, 13, 9, 30, 23, 10, "wood", 0, "x", 4)
    for x in (11, 28):
        for y in (14, 21):
            v.box(x, y, 0, x + 1, y + 1, 8, "bark", 0)
    v.cyl(20, 18, 11, 17, 3, "sea", 0, r1=2.2, cap="black")
    for z in range(18, 30):
        v.box(20 + (z - 18) // 5, 18, z, 20 + (z - 18) // 5, 18, z, "bark", 1)
    for x, z in ((17, 22), (24, 24), (18, 27), (24, 29), (21, 31), (15, 25), (26, 27)):
        v.ball(x, 18, z, 2, 1.4, 1.5, "leaf", 1 if z % 2 else 0)


def b_antlers(v, on):
    """Galhada caída, ainda com folhas de sete idades."""
    def limb(x, y, z, dx, dz, n, w=1):
        for i in range(n):
            v.box(round(x + dx * i), y, round(z + dz * i), round(x + dx * i) + w, y + 1, round(z + dz * i) + 1, "bone", 1 if i % 3 else 0)
        return round(x + dx * (n - 1)), round(z + dz * (n - 1))
    for s, tint in ((-1, "leaf"), (1, "moss")):
        limb(20 + s, 20, 0, s * .95, .55, 14, 2)
        for i, n, mat in ((3, 9, tint), (7, 10, tint), (11, 8, "gold" if s < 0 else "red")):
            x, z = limb(20 + s * (1 + i * .95), 20, i * .55, s * .25, 1, n)
            if not on:
                v.ball(x, 19, z, 2.6, 2, 2, mat, 1)
                v.ball(x - s * 2, 19, z - 3, 1.7, 1.4, 1.4, mat, 0)
    if on:
        v.ball(20, 21, 2, 4, 3, 3, "leaf", 1)


def b_strap(v, on):
    v.box(7, 16, 0, 9, 18, 28, "bark", 0, "z")
    v.box(31, 16, 0, 33, 18, 28, "bark", 0, "z")
    for x in range(10, 31, 4):
        v.box(x, 17, 2, x + 2, 18, 24, "wood", 0, "z")
    for z in (6, 19):
        v.box(9, 18, z, 31, 19, z + 1, "bark", 1)
    v.box(27, 19, 5, 28, 20, 16, "cloth", -1)
    v.ball(27.5, 20, 5, 1.8, 1.4, 1.8, "cloth", 1)
    if on:
        v.board(20, 20, 22, flame_image(1, 9, 12))
        return {**WARM, "y": -14}


def b_thicket(v, on):
    """Mata que fecha a passagem; aberta, sobra só o rastro."""
    if on:
        for x, y in ((7, 14), (33, 15), (8, 23), (32, 24)):
            v.ball(x, y, 2, 3, 2.4, 2.4, "moss", 0)
        return
    for i, (x, h) in enumerate(((8, 19), (14, 24), (20, 21), (26, 25), (32, 18))):
        v.cyl(x, 17 + i % 2 * 2, 0, h, 1.8, "bark", 0, r1=1)
        for k in range(4):
            v.ball(x + (k * 5 + i) % 7 - 3, 18 + k % 2 * 2, 4 + k * (h - 3) // 3, 4, 3, 3, "moss" if (i + k) % 3 else "leaf", (i + k) % 3 - 1)
    for z in range(3, 22, 5):
        for x in range(8, 33):
            v.front_at(x, z + (x // 3) % 3, "bark", 1)


def b_deitado(v, on):
    """Marco que o rei mandou deixar no chão."""
    b_marco(v, True)


def b_varal(v, on):
    """Corda com camisas de corte antigo."""
    for x in (4, 35):
        v.box(x, 17, 0, x + 1, 18, 27, "bark", 0, "z")
    for x in range(6, 35):
        v.box(x, 17, round(25 - 2.5 * (1 - ((x - 20) / 15) ** 2)), x, 17, round(25 - 2.5 * (1 - ((x - 20) / 15) ** 2)), "rope", 0)
    for x, mat in ((8, "white"), (18, "paper"), (27, "cloth")):
        v.box(x, 18, 11, x + 5, 18, 22, mat, 0)
        v.box(x - 1, 18, 18, x + 6, 18, 22, mat, -1 if mat != "cloth" else 0)
        v.box(x + 2, 19, 21, x + 3, 19, 22, "ink", 0)


KINDS = {f.__name__: f for f in (
    b_cart, b_marco, b_turn, b_wheel, b_whistle, b_hatch, b_slate, b_talhas, b_stump, b_branch, b_antlers, b_strap, b_thicket, b_deitado, b_varal)}

if __name__ == "__main__":
    build(KINDS, ROOT / "assets/tiles/quest_props_bastiao", "build_quest_props_bastiao.py")
