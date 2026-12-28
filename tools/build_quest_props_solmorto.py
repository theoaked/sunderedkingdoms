"""Peças dos finais de Solmorto: mesa de despacho, jarros, odres, prensa…

    python -B tools/build_quest_props_solmorto.py [--preview=<arquivo.png>]

Gera assets/tiles/quest_props_solmorto.png e .json e a folha da bolsa de fichas
que o Tesoureiro larga (assets/chars/pl_mob_bolsa_fichas). Primeiro quadro: como
se encontra. Segundo: usado, aberto ou resolvido.
"""
import json

from PIL import Image

from build_quest_props import COLD, ROOT, build, stones
from build_quest_props_lore import desk, lines


def sol_desk(v, on):
    v.box(9, 12, 0, 31, 24, 11, "stone", 0, "x", 5)
    v.box(8, 11, 12, 32, 25, 13, "wood", 0, "x", 5)
    v.box(11, 14, 14, 20, 22, 14, "paper", 1)
    lines(v, 12, 15, 7, 3)
    v.cyl(26, 15, 14, 17, 2.4, "dark", 0, cap="black")
    if on:
        v.top(13, 16, [".###.", "#...#", "#.#.#", "#...#", ".###."], {"#": ("sea", 1)})
        v.cyl(26, 21, 14, 18, 1.8, "wood", 1)
    else:
        v.cyl(26, 21, 14, 18, 1.8, "wood", -1)
        for i in range(9):
            v.front_at(12 + i * 2, 11 - i % 3 * 3, "ink", 0)


def sol_jars(v, on):
    for x, y, h, r in ((13, 15, 14, 4.2), (27, 16, 11, 3.8), (20, 21, 16, 4.6)):
        v.cyl(x, y, 0, 2, r * .6, "bronze", -1, r1=r)
        v.cyl(x, y, 3, h * .7, r, "bronze", 0, bands={int(h * .5): ("paper", 0)})
        v.cyl(x, y, h * .7 + 1, h - 2, r, "bronze", 0, r1=r * .55)
        v.cyl(x, y, h - 1, h, r * .75, "bronze", 1, cap="sea" if on else "black")


def sol_skins(v, on):
    v.box(8, 17, 0, 9, 18, 30, "bark", 0, "z")
    v.box(31, 17, 0, 32, 18, 30, "bark", 0, "z")
    v.box(7, 17, 30, 33, 18, 31, "wood", 0, "x")
    for i, x in enumerate((13, 20, 27)):
        if on and i == 1:
            continue
        z = 13 + i % 2 * 3
        for k in range(z + 8, 30):
            v.box(x, 18, k, x, 18, k, "rope", k % 2)
        v.cyl(x, 18, z + 6, z + 8, 1.2, "bark", 0)
        v.ball(x, 18, z, 3.8, 3.2, 6.5, "wood", i % 2)
        for k in range(4):
            v.front_at(x - 1, z - 3 + k * 2, "dark", 0)
    if on:
        stones(v, [(20, 22, 2)], "wood")


def sol_press(v, on):
    v.box(10, 12, 0, 30, 24, 5, "stone", -1, "x", 5)
    v.box(12, 14, 6, 14, 20, 28, "bark", 0, "z")
    v.box(26, 14, 6, 28, 20, 28, "bark", 0, "z")
    v.box(16, 14, 6, 24, 21, 9, "iron", 0)
    if on:
        for i in range(12):
            v.box(13 + i, 21, 20 - i, 14 + i, 22, 21 - i, "wood", 0)
        for i, (x, y) in enumerate(((9, 26), (15, 27), (22, 26), (29, 27), (32, 23))):
            v.cyl(x, y, 0, 1, 1.7, "gold", i % 2, cap="gold")
        return
    v.box(11, 13, 27, 29, 21, 30, "wood", 0, "x", 4)
    v.cyl(20, 17, 14, 32, 1.8, "iron", 1)
    v.box(16, 14, 11, 24, 20, 13, "iron", 1)
    v.box(13, 17, 33, 27, 18, 34, "wood", 1, "x")
    v.cyl(20, 21, 10, 10, 2.6, "gold", 1, ry=1.6)


def sol_counter(v, on):
    v.box(6, 13, 0, 34, 23, 14, "wood", 0, "z", 5)
    v.box(5, 12, 15, 35, 24, 16, "bark", 1, "x")
    v.box(8, 14, 17, 18, 21, 17, "dark", 0)
    for i in range(9 if on else 2):
        v.cyl(10 + i % 3 * 3, 16 + i // 3 * 2, 18, 18 + i % 3, 1.4, "gold", i % 3)
    v.box(23, 15, 17, 31, 20, 18, "red", 0)
    v.box(24, 15, 19, 30, 19, 19, "paper", 1)
    v.front(17, 10, [".###.", "#.#.#", ".###."], {"#": ("gold", 1)})


def sol_lance(v, on):
    stones(v, [(20, 21, 4), (15, 22, 2.4), (25, 22, 2.4)])
    v.box(20, 18, 0, 20, 19, 33, "wood", 1, "z")
    for i in range(5):
        v.box(20 - (4 - i) // 2, 18, 34 + i, 20 + (4 - i) // 2, 19, 34 + i, "iron", 1)
    if on:
        for z in range(22, 25):
            v.box(21, 19, z, 22, 19, z, "rope", 0)
        v.cyl(25, 20, 15, 21, 2.8, "gold", 0, cap="black")
        v.box(28, 20, 16, 29, 20, 19, "gold", 1)


def sol_clay(v, on):
    v.box(9, 14, 0, 31, 20, 6, "bark", 0, "x")
    v.box(10, 15, 7, 30, 18, 28, "bronze", -1)
    v.box(11, 19, 8, 29, 19, 27, "bronze", 0)
    marks = [(13, 24), (17, 22), (22, 25), (26, 23), (14, 18), (19, 17), (24, 18), (27, 16), (13, 12), (18, 11), (23, 12)]
    for i, (x, z) in enumerate(marks[: 11 if on else 4]):
        v.front(x, z, [".#.", "###", ".#."], {"#": ("dark", -1 if i % 2 else 0)})
    if on:
        v.front(26, 11, [".#.", "###", ".#."], {"#": ("paper", 1)})


def sol_house(v, on):
    v.box(5, 12, 0, 35, 19, 30, "rope" if on else "dark", 0 if on else -2, "x", 6)
    v.box(4, 11, 31, 36, 20, 33, "rope" if on else "dark", 1 if on else -1)
    v.box(14, 20, 0, 26, 20, 19, "bark", 0, "z", 4)
    v.box(13, 20, 20, 27, 20, 21, "stone" if on else "dark", 0)
    if on:
        v.front(17, 28, ["..#..", ".#.#.", "#.#.#", ".#.#.", "..#.."], {"#": ("sea", 1)})
        v.box(7, 20, 12, 11, 20, 18, "black", 0)
        v.box(29, 20, 12, 33, 20, 18, "black", 0)
        v.ball(24, 21, 9, 1.1, .8, 1.1, "gold", 1)
        return
    for x in range(6, 35, 3):
        for z in range(4 + x * 7 % 9, 30):
            v.front_at(x, z, "black", 0)


def sol_font(v, on):
    v.cyl(20, 18, 0, 7, 11, "stone", 0, ry=7.5, bands={5: ("sea", 0)})
    v.cyl(20, 18, 8, 8, 9.6, "sea" if on else "black", 0, ry=6)
    v.cyl(20, 17, 8, 22, 2.6, "stone", 1)
    v.cyl(20, 17, 23, 25, 4.2, "gold", 0, ry=3.4, cap="gold")
    if on:
        for side in (-1, 1):
            for i in range(12):
                x = 20 + side * (3 + i // 3)
                v.box(x, 21, 21 - i, x, 21, 21 - i, "white", i % 2)
        return {**COLD, "radius": 80, "y": -2}


KINDS = {f.__name__: f for f in (
    sol_desk, sol_jars, sol_skins, sol_press, sol_counter, sol_lance, sol_clay, sol_house, sol_font)}
# Crônicas ficam sempre no primeiro quadro: versões já resolvidas.
KINDS |= {"%s_done" % k: (lambda v, _on, f=KINDS[k]: f(v, True)) for k in ("sol_lance", "sol_font", "sol_clay")}


def coin_bag():
    """Folha de criatura com a bolsa no chão: só a morte a mostra (Corpse)."""
    from build_quest_props import volume
    v = volume()
    v.ball(20, 19, 4, 7, 5, 6, "wood", 0)
    v.cyl(20, 19, 9, 11, 2, "bark", 0, r1=3)
    v.box(17, 22, 8, 23, 22, 8, "gold", 1)
    for i, (x, y) in enumerate(((8, 22), (11, 26), (29, 25), (32, 21), (27, 28))):
        v.cyl(x, y, 0, 1, 1.8, "gold", i % 2, cap="gold")
    art = v.render()
    art = art[0] if isinstance(art, tuple) else art
    box = art.getbbox()
    art = art.crop(box)
    sheet = Image.new("RGBA", (44 * 4, 44 * 2))
    for i in range(4):
        for row in range(2):
            sheet.paste(art, (44 * i + 22 - art.width // 2, 44 * row + 40 - art.height), art)
    out = ROOT / "assets/chars/pl_mob_bolsa_fichas"
    sheet.save(out.with_suffix(".png"))
    anims = {"walk": [0, 0, 44, 1, 1], "hurt": [0, 44, 44, 1, 1]}
    out.with_suffix(".json").write_text(json.dumps({"foot": 15.0, "layers": [
        {"anims": anims, "texture": "res://assets/chars/pl_mob_bolsa_fichas.png", "z": 0}]}, indent="\t") + "\n", encoding="utf8")


if __name__ == "__main__":
    build(KINDS, ROOT / "assets/tiles/quest_props_solmorto", "build_quest_props_solmorto.py")
    coin_bag()
