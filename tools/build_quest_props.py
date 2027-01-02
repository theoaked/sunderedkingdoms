"""Objetos das missões no mapa: braseiro, muda, lápide, runa, pista e outros.

    python -B tools/build_quest_props.py [--preview=<arquivo.png>]

Gera assets/tiles/quest_props.png e quest_props.json. Cada tipo tem dois
quadros: antes e depois de usado. `rect` é o recorte, `anchor` o ponto do
recorte que fica no meio da base da célula, `light` a luz do quadro.
Mesmos volumes e cores da mobília (voxel_art.py). Requer Pillow.
"""
from pathlib import Path
import json
import sys

from PIL import Image

from build_furniture import flame_image, rgb
from voxel_art import Volume, noise, ramp

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/tiles/quest_props"
COLORS = {
    "stone": "#8d8a94", "dark": "#5b5664", "moss": "#5f8a45", "wood": "#8f5f36", "bark": "#6a4630",
    "iron": "#6c7286", "gold": "#dda044", "bronze": "#b9793a", "earth": "#7d5636", "leaf": "#5da044",
    "bloom": "#e06a9a", "white": "#efe6d2", "bone": "#e2d6b8", "red": "#b23a3a", "cloth": "#c8503c",
    "rope": "#c2a066", "paper": "#efe2bd", "ink": "#4a3550", "sea": "#4f8fb0", "crystal": "#6fd0e0",
    "ore": "#e0a83c", "ash": "#5a4c54", "black": "#2b2030",
}
WARM = {"radius": 120, "color": [1.0, 0.72, 0.38]}
COLD = {"radius": 90, "color": [0.45, 0.85, 1.0]}


def volume():
    r = {k: ramp(c) for k, c in COLORS.items()}
    r["fire"] = [rgb(c) for c in "4a1220 7a1c20 a82a1f d24a1e ea6a1e f58c24 ffab35 ffc955 ffe07f fff0b0 fffbe6".split()]
    r["glow"] = [rgb(c) for c in "14345e 1c4f86 2a74ac 3f9bcb 5fc0e0 86dcf0 a8ecf8 c4f5fc dcfbff effdff ffffff".split()]
    return Volume(40, 32, r, rgb("281b14"))


def stones(v, spots, mat="stone"):
    for i, (x, y, r) in enumerate(spots):
        v.ball(x, y, r * .6, r, r * .85, r * .9, mat, noise(x, y, i) % 3 - 1)


def brazier(v, on):
    v.cyl(20, 18, 0, 2, 6.5, "dark", 0)
    v.cyl(20, 18, 3, 11, 2.2, "iron", 0, bands={6: ("gold", 0), 7: ("gold", -1)})
    v.cyl(20, 18, 12, 17, 4, "iron", 1, r1=8)
    v.cyl(20, 18, 18, 18, 8.4, "gold", 0, cap="black")
    for i in range(7):
        v.box(16 + i, 16 + i % 3, 19, 17 + i, 18 + i % 3, 19 + i % 2, "bark" if not on else "fire", i % 3 - 1 if not on else -2)
    if on:
        v.board(20, 20, 20, flame_image(1, 13, 17))
        return {**WARM, "y": -14}


def campfire(v, on):
    stones(v, [(12, 18, 3), (15, 13, 3), (21, 11, 3), (27, 14, 3), (28, 19, 3), (24, 23, 3), (17, 23, 3)])
    v.roll(13, 27, 18, 2, 2, 2, "bark", 0, grain=True)
    v.roll_y(20, 12, 23, 4, 2, 2, "wood", 0, grain=True)
    if on:
        v.board(20, 20, 5, flame_image(0, 15, 18))
        return {**WARM, "y": -4}


def sapling(v, on):
    v.ball(20, 18, 0, 9, 6.5, 4, "earth", 0, half=True)
    for i in range(12):
        v.top_at(12 + noise(i, 1) % 17, 13 + noise(i, 2) % 10, "earth", -2)
    if on:
        v.cyl(20, 18, 3, 15, 1.3, "bark", 1)
        for x, y, z, r in ((20, 18, 19, 6), (15, 18, 15, 4), (25, 17, 15, 4), (20, 20, 14, 3)):
            v.ball(x, y, z, r, r * .8, r * .8, "leaf", noise(x, z) % 2)
        for x, z in ((17, 20), (23, 18), (20, 23), (14, 15)):
            v.front_at(x, z, "bloom", 2)


def grave(v, on):
    v.box(9, 14, 0, 31, 25, 1, "earth", 0, "x")
    v.box(12, 11, 0, 28, 14, 16, "stone", 0)
    v.roll_y(20, 11, 14, 16, 8.2, 6, "stone", 0, half=True)
    v.front(17, 17, ["..#..", "..#..", "#####", "..#..", "..#..", "..#.."], {"#": ("dark", -2)})
    for x in range(12, 29, 3):
        v.front_at(x, noise(x) % 5, "moss", 0)
    if on:
        for x in (12, 16):
            v.cyl(x, 21, 2, 6, 1.4, "white", 0)
            v.board(x, 22, 7, flame_image(x % 4, 5, 7))
        for i, x in enumerate((21, 24, 27, 29)):
            v.ball(x, 21 + i % 2, 4, 1.8, 1.8, 1.6, "bloom" if i % 2 else "gold", 1)
            v.cyl(x, 21 + i % 2, 2, 3, .6, "leaf", 0)
        return {**WARM, "radius": 70, "y": 2}


def rune(v, on):
    stones(v, [(10, 21, 3), (30, 20, 3), (27, 24, 2)], "dark")
    for z in range(25):
        half = 7.5 - (z / 25) ** 2 * 3 + (noise(z // 4) % 2) * .5
        v.box(20 - half, 14, z, 20 + half, 20, z, "dark", 0 if noise(z // 3, 3) > 60 else -1)
    glyph = ["..#..", ".#.#.", "#.#.#", "..#..", "#####", "..#..", ".#.#.", "#...#"]
    v.front(18, 18, glyph, {"#": ("glow", 2) if on else ("black", 0)})
    if on:
        for x, z in ((12, 6), (28, 11), (14, 17)):
            v.front_at(x, z, "glow", 3)
        return {**COLD, "y": -2}


def clue(v, on):
    if on:
        v.box(15, 17, 0, 25, 23, 0, "paper", -1)
        return
    for i, (x, y) in enumerate(((9, 23), (14, 19), (19, 22), (24, 17), (29, 20))):
        v.box(x, y, 0, x + 2, y + 1, 0, "ink", 0)
        v.box(x + 1, y - 2, 0, x + 2, y - 2, 0, "ink", 0)
    v.box(17, 12, 0, 25, 17, 1, "paper", 1)
    v.top(18, 13, ["######", "......", "####.."], {"#": ("ink", 0)})
    v.ball(28, 14, 1, 2, 2, 1.6, "red", 1)


def satchel(v, on):
    v.ball(20, 19, 4, 8.5, 5.5, 7, "bark" if on else "wood", 0)
    v.box(13, 22, 5, 27, 23, 10, "bark", 1)
    v.front_at(20, 6, "gold", 2)
    v.front_at(19, 6, "gold", 0)
    for i in range(14):
        v.box(9 + i, 14 - i // 5, 8 + round((i * (13 - i)) / 6), 9 + i, 14 - i // 5, 9 + round((i * (13 - i)) / 6), "rope", 0)
    if not on:
        v.box(25, 24, 0, 31, 28, 0, "paper", 1)
        v.ball(11, 25, 1, 1.6, 1.6, 1.2, "gold", 2)


def crate(v, on):
    v.box(10, 11, 0, 30, 25, 14, "wood", 0, "x", 5)
    for x in (10, 28):
        v.box(x, 11, 0, x + 2, 26, 14, "bark", 1)
    v.front(14, 11, ["#...........#", ".##.......##.", "...##...##...", ".....###.....", "...##...##...", ".##.......##."], {"#": ("bark", 0)})
    if on:
        v.cut(12, 13, 12, 28, 23, 14)
        for i in range(9):
            v.ball(14 + i * 1.6, 15 + noise(i) % 7, 12, 2, 2, 2, ("cloth", "gold", "sea")[i % 3], 0)


def wreck(v, on):
    v.box(8, 12, 5, 30, 21, 7, "wood", 0, "x", 4)
    v.box(8, 12, 8, 30, 12, 12, "wood", -1, "x", 3)
    v.box(8, 21, 8, 21 if not on else 30, 21, 12, "wood", 1, "x", 3)
    for cx, up in ((13, True), (27, on)):
        for x in range(cx - 7, cx + 8):
            for z in range(0, 15):
                d = ((x - cx) ** 2 + (z - 7) ** 2) ** .5
                if 5 <= d <= 7 or d <= 1.6 or (d < 6 and (x == cx or z == 7)):
                    if up:
                        v.vox[x, 23, z] = ("bark", 0, None)
                        v.vox[x, 24, z] = ("bark", 1, None)
                    else:
                        v.vox[x + 3, 24 + (z - 7) // 2, 0] = ("bark", 0, None)
    v.ball(16, 16, 10, 5, 3.5, 3.5, "paper", 0)
    v.ball(24, 16, 9, 4, 3, 3, "rope", 0)


def banner(v, on):
    stones(v, [(16, 19, 3), (21, 21, 3), (24, 17, 3)])
    v.cyl(20, 18, 0, 34, 1.2, "bark", 1, bands={34: ("gold", 1), 33: ("gold", 0)})
    for z in range(16, 32):
        wave = round(1.4 * ((z % 8) / 8))
        long = 14 if z > 20 else 14 - (20 - z) * 2
        for x in range(long):
            v.vox[21 + x, 18 + (1 if (x // 4 + wave) % 2 else 0), z] = ("cloth", (x // 4) % 2, None)
    v.front(25, 28, [".#.", "###", ".#.", "###", ".#."], {"#": ("gold", 2)})


def herbs(v, on):
    for i in range(16):
        x, y = 11 + noise(i, 4) % 19, 14 + noise(i, 5) % 9
        h = 3 + noise(i, 6) % 4 if not on else 1
        v.cyl(x, y, 0, h, .7, "leaf", noise(i) % 3 - 1)
        if not on:
            v.ball(x, y, h + 1, 2, 2, 1.8, "leaf", i % 2)
            if i % 2:
                v.ball(x, y, h + 3, 1.4, 1.4, 1.2, ("bloom", "white", "gold")[i % 3], 2)


def bell(v, on):
    for x in (9, 29):
        v.box(x, 16, 0, x + 2, 19, 28, "bark", 0, "z")
    v.box(7, 16, 27, 33, 19, 30, "wood", 1, "x")
    v.cyl(20.5, 17.5, 23, 26, 1.2, "iron", 0)
    v.cyl(20.5, 17.5, 11, 22, 7, "bronze", 0, r1=3.4, bands={11: ("gold", 0), 13: ("gold", 0)})
    v.ball(20.5, 17.5, 9.5, 1.8, 1.8, 1.8, "iron", 0)
    if on:
        for x, z in ((11, 15), (12, 19), (30, 13), (29, 18)):
            v.board(x, 21, z, Image.new("RGBA", (1, 3), (255, 236, 160, 255)))
        return {**WARM, "radius": 60, "y": -4}


def cairn(v, on):
    for z, r in ((3, 9), (8, 7), (13, 5), (17, 3.4), (20, 2.2)):
        v.ball(20 + noise(z) % 2, 18, z, r, r * .75, 3.2, "stone", noise(z, 1) % 3 - 1)
    if on:
        v.cyl(20, 18, 22, 33, .8, "bark", 0)
        for z in range(27, 33):
            v.box(21, 18, z, 21 + (z - 26) * 1.4, 18, z, "sea", z % 2)


def totem(v, on):
    if on:
        v.cyl(20, 18, 0, 5, 3.5, "bark", 0)
        v.roll(8, 24, 24, 3, 3, 3, "bark", -1, grain=True)
        v.ball(29, 24, 3, 3.6, 3, 3, "bone", 0)
        return
    v.cyl(20, 18, 0, 22, 3.4, "bark", 0, bands={5: ("red", 0), 6: ("red", 0), 12: ("red", 0), 13: ("red", 0)})
    v.box(9, 17, 17, 31, 18, 18, "wood", 0)
    for x in (10, 30):
        v.ball(x, 18, 13, 2, 1.6, 2.6, "bone", 0)
        v.box(x, 18, 15, x, 18, 17, "rope", 0)
    v.ball(20, 18, 26, 5, 4, 4.6, "bone", 1)
    v.front(17, 27, ["##.##", "##.##", "..#..", "#.#.#"], {"#": ("black", -1)})
    for s in (-1, 1):
        for i in range(5):
            v.box(20 + s * (5 + i), 18, 28 + i, 20 + s * (5 + i), 18, 29 + i, "bone", 0)


def cage(v, on):
    v.box(9, 11, 0, 31, 25, 2, "bark", 0, "x", 4)
    v.box(9, 11, 21, 31, 25, 23, "bark", 1, "x", 4)
    for x in range(9, 32, 4):
        for y in (11, 25):
            if not (on and y == 25 and 13 < x < 27):
                v.box(x, y, 3, x, y, 20, "iron", 1)
    for y in range(11, 26, 5):
        for x in (9, 31):
            v.box(x, y, 3, x, y, 20, "iron", 0)
    if not on:
        v.box(19, 25, 9, 22, 26, 13, "gold", 0)


def ore(v, on):
    stones(v, [(13, 18, 7), (25, 17, 8), (19, 14, 8), (20, 22, 5)], "dark")
    for i in range(14 if not on else 3):
        x, z = 9 + noise(i, 8) % 22, 2 + noise(i, 9) % 11
        v.front(x, z, ["##", "##"], {"#": ("ore", i % 3)})
    if on:
        stones(v, [(31, 24, 2), (9, 25, 2), (14, 26, 2)], "stone")


def net(v, on):
    v.cyl(12, 17, 0, 20, 1.1, "bark", 0)
    v.cyl(29, 17, 0, 20, 1.1, "bark", 0)
    for x in range(12, 30):
        sag = round(4 * (1 - abs(x - 20.5) / 9))
        for z in range(4, 18 - sag):
            if (x + z) % 4 == 0 or (x - z) % 4 == 0:
                if on or not (17 < x < 25 and z < 12):
                    v.vox[x, 17, z] = ("rope", 0, None)
    for x in (15, 20, 25):
        v.ball(x, 19, 2, 2, 1.8, 1.8, "red" if x != 20 else "white", 0)


def snare(v, on):
    v.cyl(20, 18, 0, 1, 8, "iron", 0, ry=6)
    for i in range(9):
        a = 13 + i * 1.8
        if on:
            v.box(a, 18, 2, a, 18, 7 if i % 2 else 5, "iron", 1)
        else:
            v.box(a, 12 + abs(i - 4) // 2, 2, a, 12 + abs(i - 4) // 2, 5, "iron", 2)
            v.box(a, 24 - abs(i - 4) // 2, 2, a, 24 - abs(i - 4) // 2, 5, "iron", 2)
    for i in range(6):
        v.box(28 + i, 20 + i // 2, 0, 28 + i, 20 + i // 2, 1, "iron", i % 2)


def crystal(v, on):
    stones(v, [(13, 20, 4), (27, 20, 4), (20, 22, 4)], "ash")
    if on:
        v.cyl(20, 17, 0, 3, 4, "crystal", -2, r1=2)
        return
    for x, y, r, h in ((20, 16, 4, 24), (14, 18, 3, 14), (26, 18, 3, 16), (22, 21, 2.4, 9)):
        v.cyl(x, y, 0, h * .7, r, "crystal", 0)
        v.cyl(x, y, h * .7 + 1, h, r, "crystal", 1, r1=.4)
    return {**COLD, "y": -2}


def altar(v, on):
    v.box(8, 11, 0, 32, 25, 3, "dark", 0)
    v.box(11, 13, 4, 29, 23, 13, "stone", 0, "x", 5)
    v.box(8, 11, 14, 32, 25, 16, "stone", 1)
    v.front(17, 11, ["..#..", ".#.#.", "#.#.#", ".#.#.", "..#.."], {"#": ("gold", 1)})
    if on:
        v.cyl(20, 18, 17, 20, 3, "gold", 0, r1=4.4)
        v.board(20, 20, 21, flame_image(2, 9, 13, True))
        return {**COLD, "y": -10}


KINDS = {f.__name__: f for f in (
    brazier, campfire, sapling, grave, rune, clue, satchel, crate, wreck, banner,
    herbs, bell, cairn, totem, cage, ore, net, snare, crystal, altar)}


def build(kinds, out, source):
    """Desenha `kinds` (nome -> função) em `out`.png/.json. Usado também pelas
    folhas extras (build_quest_props_lore.py e outras)."""
    drawn, x, y, tall, pos = [], 0, 0, 0, {}
    for name, fn in kinds.items():
        for on in (False, True):
            v = volume()
            light = fn(v, on)
            im, left, top = v.render("s")
            if light:
                sources = [p for p, voxel in v.vox.items() if voxel[0] in ("fire", "glow")]
                sources += [(x,y,z) for (x,y,z,face), (mat, level) in v.skin.items() if mat == "glow"]
                if v.boards:
                    sources = [board[:3] for board in v.boards]
                if sources:
                    light = dict(light, x=round(sum(x-20 for x, y, z in sources)/len(sources)))
            drawn.append((name, im, left, top, light))
    for i, (name, im, *_rest) in enumerate(drawn):
        if x + im.width > 512:
            x, y, tall = 0, y + tall + 1, 0
        pos[i] = (x, y)
        x, tall = x + im.width + 1, max(tall, im.height)
    sheet = Image.new("RGBA", (512, y + tall))
    data = {"_doc": f"Gerado por tools/{source}. Não edite.", "kinds": {}}
    for i, (name, im, left, top, light) in enumerate(drawn):
        sheet.paste(im, pos[i])
        frame = {"rect": [*pos[i], im.width, im.height], "anchor": [20 - left, 28 - top]}
        if light:
            frame["light"] = light
        data["kinds"].setdefault(name, {"frames": []})["frames"].append(frame)
    sheet.save(out.with_suffix(".png"))
    out.with_suffix(".json").write_text(json.dumps(data, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")
    for arg in sys.argv[1:]:
        if arg.startswith("--preview="):
            big = Image.new("RGBA", (10 * 100, -(-len(drawn) // 10) * 120), (104, 132, 84, 255))
            for i, (name, im, *_rest) in enumerate(drawn):
                k = im.resize((im.width * 2, im.height * 2), 0)
                big.alpha_composite(k, (i % 10 * 100 + 50 - k.width // 2, i // 10 * 120 + 112 - k.height))
            big.save(arg.split("=", 1)[1])


if __name__ == "__main__":
    build(KINDS, OUT, "build_quest_props.py")
