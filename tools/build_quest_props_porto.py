"""Peças dos finais do Porto da Bruma e as folhas dos dois chefes.

    python -B tools/build_quest_props_porto.py [--preview=<arquivo.png>]

Gera assets/tiles/quest_props_porto.png/.json (lidos junto com quest_props) e
as folhas pl_mob_pratico_sal, pl_mob_corretor_mortos e pl_npc_marejada, feitas
por troca de cor e escala das pessoas do Porto que já existem. Requer Pillow.
"""
from pathlib import Path
import json
import math

from PIL import Image

import build_quest_props as base
from build_quest_props import COLD, ROOT, WARM, stones
from voxel_art import Volume, noise

CHARS = ROOT / "assets/chars"


def rope_coil(v, cx, cy, r, z0, turns, lvl=0):
    for k in range(turns):
        v.cyl(cx, cy, z0 + k * 2, z0 + k * 2 + 1, r - k * .3, "rope", lvl + k % 2, ry=r * .7)
    v.cyl(cx, cy, z0 + turns * 2 - 1, z0 + turns * 2, r * .35, "dark", -1, ry=r * .25)


def porto_lens(v, on):
    """Luz de quarentena: acesa (0) e coberta pela lâmina de latão (1)."""
    v.box(13, 13, 0, 27, 23, 3, "stone", -1)
    v.cyl(20, 18, 4, 15, 2.4, "iron", 0, bands={5: ("bronze", 0), 14: ("bronze", 1)})
    v.cyl(20, 18, 16, 17, 6, "bronze", 0)
    if on:
        v.ball(20, 18, 24, 6.2, 5, 6.4, "bronze", 0)
        v.box(15, 23, 19, 25, 23, 29, "bronze", 1)
        v.front(18, 26, ["#.#", ".#.", "#.#"], {"#": ("dark", 0)})
        return None
    v.ball(20, 18, 24, 6.2, 5, 6.4, "fire", 2)
    v.ball(20, 20, 25, 3.2, 3.6, 3.4, "fire", 5)
    for x in (13, 27):
        v.box(x, 18, 18, x, 19, 30, "bronze", 0)
    v.box(13, 18, 31, 27, 19, 31, "bronze", 1)
    return {"radius": 130, "color": [1.0, 0.86, 0.42], "y": -12}


def porto_reel(v, on):
    """Rolo da cordoaria: travado, com o cabo tenso (0), e solto (1)."""
    for x in (8, 30):
        v.box(x, 13, 0, x + 2, 23, 3, "bark", 0)
        v.box(x, 17, 3, x + 2, 19, 20, "bark", 1, "z")
    v.roll(9, 31, 18, 15, 1.6, 1.6, "iron", 0)
    if not on:
        v.roll(12, 28, 18, 15, 6.5, 8, "rope", 0)
        for x in range(12, 29, 3):
            v.roll(x, x, 18, 15, 7, 8.5, "rope", -2)
        v.box(31, 20, 8, 33, 22, 22, "red", 0)
        return
    v.roll(14, 26, 18, 15, 2.6, 3, "wood", 0, grain=True)
    for i in range(16):
        v.box(11 + i, 24 + noise(i, 3) % 3, 0, 12 + i, 25 + noise(i, 3) % 3, 1, "rope", i % 2)
    v.box(31, 22, 1, 38, 23, 2, "red", 0)


def porto_pump(v, on):
    """Bomba de porão: alavanca em cima, seca (0); baixada, jorrando (1)."""
    v.box(12, 14, 0, 28, 23, 4, "wood", -1, "x", 4)
    v.cyl(17, 18, 5, 20, 3.6, "bronze", 0, bands={6: ("iron", 0), 19: ("iron", 0)})
    v.cyl(17, 18, 21, 27, 1, "iron", 1)
    tilt = -4 if on else 5
    for i in range(17):
        z = 26 + round(tilt * i / 16)
        v.box(15 + i, 17, z, 15 + i, 18, z + 1, "bark", 1)
    v.box(20, 19, 13, 25, 21, 15, "bronze", 1)
    if on:
        for z in range(1, 13):
            v.box(25, 21, z, 26, 22, z, "sea", 2 if z % 3 else 4)
        v.ball(26, 24, 0, 5, 3, 1.6, "sea", 1)


def porto_cot(v, on):
    """Leito de bordo: rede amarrada por cima (0); manta dobrada, vazio (1)."""
    for x in (6, 32):
        for y in (13, 24):
            v.box(x, y, 0, x + 1, y + 1, 9, "bark", 0)
    v.box(6, 12, 6, 33, 25, 7, "wood", 0, "x", 4)
    v.box(7, 13, 8, 32, 24, 9, "white", 0)
    v.box(26, 14, 10, 31, 23, 11, "white", 2)
    if on:
        v.box(8, 15, 10, 14, 22, 12, "sea", -1)
        v.box(8, 18, 13, 14, 19, 13, "sea", 2)
        return
    v.ball(17, 18, 10, 10, 4.6, 3.6, "sea", -2, half=True)
    v.ball(28, 18, 12, 2.6, 2.4, 2, "earth", 2)
    for i in range(27):
        for y in range(12, 26):
            if (i + y) % 5 == 0 or (i - y) % 5 == 0:
                v.top_at(7 + i, y, "rope", 1)


def porto_boat(v, on):
    """Bote de fundo raso: cru (0) e pintado de azul (1)."""
    mat = "sea" if on else "wood"
    for x in range(2, 39):
        t = (x - 20) / 18.5
        w = 8.2 * (1 - t * t) ** .5
        rise = round(5 * t * t)
        for y in range(int(18 - w), int(18 + w) + 1):
            edge = abs(y - 18) > w - 1.6
            v.box(x, y, rise if edge else 1, x, y, (8 if edge else 2) + rise, mat if edge else "bark", (1 if on else 0) if edge else 0)
    for x in (12, 26):
        v.box(x, 12, 6, x + 2, 24, 7, "wood", 1, "y")
    if on:
        v.front(17, 7, ["..#..", "#####", ".###.", "#...#"], {"#": ("white", 2)})
    for i in range(24):
        v.box(8 + i, 14, 9 + i // 9, 8 + i, 14, 10 + i // 9, "wood", 0)


def porto_star(v, on):
    """A tira de lona com a estrela, estendida num varal; (1) com linha nova."""
    for x in (8, 31):
        v.box(x, 17, 0, x + 1, 18, 27, "bark", 0, "z")
    v.box(7, 17, 27, 33, 18, 28, "rope", 0)
    for x in range(11, 30):
        for z in range(7 + (x % 5 == 0), 27):
            v.box(x, 18 + (x // 4) % 2, z, x, 18 + (x // 4) % 2, z, "paper", 0 if x % 4 else -1)
    star = [".....#.....", ".....#.....", "....###....", "###########", "..#######..",
            "...#####...", "..###.###..", ".##.....##."]
    v.front(15, 22, star, {"#": ("red" if on else "ink", 1)})
    if on:
        v.box(27, 20, 9, 27, 20, 12, "iron", 3)
        v.box(27, 20, 5, 27, 20, 8, "red", 1)


def porto_coat(v, on):
    """A farda do prático: em pé, oca (0); caída no sal (1)."""
    v.ball(20, 19, 0, 11, 6.5, 2.4 if on else 3, "white", 1, half=True)
    if on:
        v.box(11, 15, 2, 28, 22, 4, "sea", -2)
        v.box(24, 20, 3, 33, 23, 4, "sea", -2)
        v.box(19, 16, 5, 20, 21, 5, "gold", 1)
        v.cyl(14, 24, 1, 2, 4.4, "sea", -3, ry=2.6)
        v.cyl(14, 24, 3, 6, 2.6, "sea", -2, ry=1.8)
        return
    v.cyl(20, 18, 3, 20, 6, "sea", -2, r1=5)
    for x in (13, 26):
        v.box(x, 17, 8, x + 1, 19, 19, "sea", -2)
        v.ball(x + .5, 18, 7, 2, 2, 2, "white", 1)
    for z in (8, 12, 16):
        v.front_at(20, z, "gold", 2)
    v.box(17, 15, 21, 23, 20, 22, "black", -1)
    v.cyl(20, 18, 26, 27, 7, "sea", -3)
    v.cyl(20, 18, 28, 31, 4, "sea", -2)


def porto_buoy(v, on):
    """Boias de cortiça numa linha."""
    for i, (x, y) in enumerate(((9, 21), (17, 17), (25, 20), (32, 16))):
        v.ball(x, y, 2, 3, 2.6, 2.8, "rope" if i % 2 else "wood", 1)
        v.box(x - 1, y, 5, x + 1, y, 5, "red" if on else "white", 0)
    for x in range(9, 33):
        v.box(x, 19, 0, x, 19, 0, "rope", x % 2)


KINDS = {f.__name__: f for f in (
    porto_lens, porto_reel, porto_pump, porto_cot, porto_boat, porto_star, porto_coat, porto_buoy)}


def tide(on):
    """Água da maré: cheia, de borda a borda (0), e a poça que fica (1)."""
    im = Image.new("RGBA", (32, 32))
    deep, mid, foam = (30, 84, 112), (45, 116, 146), (190, 232, 236)
    for y in range(32):
        for x in range(32):
            wave = math.sin((x * 2 + y) * math.tau / 32) + math.sin((x - y * 3) * math.tau / 32)
            if on:
                if (x - 15) ** 2 / 90 + (y - 17) ** 2 / 34 + wave * .18 < 1:
                    im.putpixel((x, y), (*(mid if wave > .6 else deep), 120))
            else:
                c = mid if wave > .35 else deep
                if abs(wave - 1.25) < .12:
                    c = foam
                im.putpixel((x, y), (*c, 236))
    return im


def props():
    out = ROOT / "assets/tiles/quest_props_porto"
    base.build(KINDS, out, "build_quest_props_porto.py")
    # A maré não é volume: entra depois, em azulejo de 32 × 32 sem contorno.
    sheet = Image.open(out.with_suffix(".png")).convert("RGBA")
    data = json.loads(out.with_suffix(".json").read_text(encoding="utf-8"))
    grown = Image.new("RGBA", (512, sheet.height + 33))
    grown.paste(sheet)
    frames = []
    for i, on in enumerate((False, True)):
        grown.paste(tide(on), (i * 33, sheet.height + 1))
        frames.append({"rect": [i * 33, sheet.height + 1, 32, 32], "anchor": [16, 31]})
    data["kinds"]["porto_tide"] = {"frames": frames}
    grown.save(out.with_suffix(".png"))
    out.with_suffix(".json").write_text(json.dumps(data, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")


# ------------------------------------------------------------------ folhas

def scale3x(im):
    """Triplica com a regra Scale3x (só cores que já existem)."""
    w, h = im.size
    src = im.load()
    out = Image.new("RGBA", (w * 3, h * 3))
    px = out.load()

    def at(x, y):
        return src[x, y] if 0 <= x < w and 0 <= y < h else (0, 0, 0, 0)

    for y in range(h):
        for x in range(w):
            a, b, c = at(x - 1, y - 1), at(x, y - 1), at(x + 1, y - 1)
            d, e, f = at(x - 1, y), at(x, y), at(x + 1, y)
            g, i_, k = at(x - 1, y + 1), at(x, y + 1), at(x + 1, y + 1)
            n = [e] * 9
            if b != i_ and d != f:
                n[0] = d if d == b else e
                n[1] = b if (d == b and e != c) or (b == f and e != a) else e
                n[2] = f if b == f else e
                n[3] = d if (d == b and e != g) or (d == i_ and e != a) else e
                n[5] = f if (b == f and e != k) or (i_ == f and e != c) else e
                n[6] = d if d == i_ else e
                n[7] = i_ if (d == i_ and e != k) or (i_ == f and e != g) else e
                n[8] = f if i_ == f else e
            for j in range(9):
                px[x * 3 + j % 3, y * 3 + j // 3] = n[j]
    return out


def grow(im, num=3, den=2):
    """1,5 vez: triplica e fica com a cor mais comum de cada bloco de 2."""
    big = scale3x(im)
    w, h = im.width * num // den, im.height * num // den
    out = Image.new("RGBA", (w, h))
    for y in range(h):
        for x in range(w):
            block = [big.getpixel((x * 2 + i, y * 2 + j)) for j in range(2) for i in range(2)]
            out.putpixel((x, y), max(block, key=lambda c: (block.count(c), c[3], -sum(c[:3]))))
    return out


def recolor(im, fn):
    out = im.copy()
    px = out.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a:
                px[x, y] = (*fn(r, g, b, x, y), a)
    return out


def tone(stops, light):
    light = min(max(light, 0.0), 0.999) * (len(stops) - 1)
    i = int(light)
    t = light - i
    return tuple(round(p + (q - p) * t) for p, q in zip(stops[i], stops[i + 1]))


def ramp_of(*codes):
    return [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in codes]


def luma(r, g, b):
    return (r * .3 + g * .59 + b * .11) / 255


def is_skin(r, g, b):
    return r > 120 and r > g > b and r - b > 45


def salt(r, g, b, x, y):
    """Prático de Sal: farda lavada pelo mar, crostas claras, sem rosto."""
    if is_skin(r, g, b):
        return (18, 16, 30)
    l = luma(r, g, b)
    c = tone(ramp_of("161827", "2f4657", "5f8593", "a9c6c4", "eaf3e6", "ffffff"), l * 1.35 + .04)
    if l > .1 and noise(x // 2, y // 2, 5) > 236:
        c = (244, 250, 240)
    return c


def broker(r, g, b, x, y):
    """Corretor de Mortos: casaco cor de vinho escuro, vidro no lugar dos olhos."""
    l = luma(r, g, b)
    if is_skin(r, g, b) and r - b > 90:  # chapéu e capa de palha
        return tone(ramp_of("1a1022", "3a1c3e", "6a2c55", "9b4a70", "d98aa0"), l * 1.1)
    if is_skin(r, g, b):
        return tone(ramp_of("3a2a3c", "8d7f92", "cfc6cf", "f0ecee"), l)
    return tone(ramp_of("0e0b18", "231a35", "3f3359", "6a6a92", "a8d8dc", "e6ffff"), l * 1.1)


def sailor(r, g, b, x, y):
    """Marejada: azul da casa trocado por ferrugem e vela crua."""
    if is_skin(r, g, b) or luma(r, g, b) < .12:
        return (r, g, b)
    l = luma(r, g, b)
    if b > r + 18:
        return tone(ramp_of("1d1420", "5a2323", "9c4028", "cf6f3a", "f2c07a", "fff0cc"), l * 1.25)
    return (r, g, b)


def sheet(out, source, fn, bigger=True, fights=True):
    im = Image.open(CHARS / f"{source}.png").convert("RGBA")
    info = json.loads((CHARS / f"{source}.json").read_text(encoding="utf-8"))
    x0, y0, size, cols, rows = info["layers"][0]["anims"]["walk"]
    walk = im.crop((x0, y0, x0 + size * cols, y0 + size * rows))
    foot = float(info["foot"])
    if bigger:
        frames = Image.new("RGBA", (size * 3 // 2 * cols, size * 3 // 2 * rows))
        for r in range(rows):
            for c in range(cols):
                frames.paste(grow(walk.crop((c * size, r * size, (c + 1) * size, (r + 1) * size))), (c * size * 3 // 2, r * size * 3 // 2))
        walk, size, foot = frames, size * 3 // 2, foot * 1.5
    walk = recolor(walk, fn)
    anims = {"walk": [0, 0, size, cols, rows]}
    high = size * (rows * 2 + 1 if fights else rows)
    done = Image.new("RGBA", (size * cols, high))
    done.paste(walk)
    if fights:
        # Golpe: recua dois quadros, avança três e volta (linhas: N, O, S, L).
        push = [-2, -4, 1, 6, 8, 5, 2, 0]
        for r, (dx, dy) in enumerate(((0, -1), (-1, 0), (0, 1), (1, 0))):
            for i, p in enumerate(push):
                src = walk.crop(((i % cols) * size, r * size, (i % cols + 1) * size, (r + 1) * size))
                cell = Image.new("RGBA", (size, size))
                cell.paste(src, (round(dx * p), round(dy * p * .7)))
                done.paste(cell, (i * size, (rows + r) * size))
        anims["slash"] = [0, rows * size, size, 8, rows]
        # Queda: a roupa esvazia e fica no chão.
        front = walk.crop((0, 2 * size, size, 3 * size))
        box = front.getbbox()
        body = front.crop(box)
        floor = round(size / 2 + foot)
        for i in range(8):
            t = min(i / 6, 1.0)
            w, h = round(body.width * (1 + .55 * t)), max(5, round(body.height * (1 - .82 * t)))
            flat = body.resize((min(w, size), h), Image.NEAREST)
            cell = Image.new("RGBA", (size, size))
            cell.paste(flat, ((size - flat.width) // 2, floor - h))
            done.paste(cell, (i * size, rows * 2 * size))
        anims["hurt"] = [0, rows * 2 * size, size, 8, 1]
    done.save(CHARS / f"{out}.png")
    (CHARS / f"{out}.json").write_text(json.dumps({
        "foot": foot, "layers": [{"anims": anims, "texture": f"res://assets/chars/{out}.png", "z": 0}],
        "porto": "Gerado por tools/build_quest_props_porto.py a partir de " + source,
    }, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")


if __name__ == "__main__":
    props()
    sheet("pl_mob_pratico_sal", "pl_npc_merchant_porto_bruma", salt)
    sheet("pl_mob_corretor_mortos", "pl_npc_traveler_porto_bruma", broker)
    sheet("pl_npc_marejada", "pl_npc_villager_porto_bruma", sailor, bigger=False, fights=False)
