"""Folhas dos chefes do Bastião, feitas de arte que já existe.

    python -B tools/build_chars_bastiao.py [--preview=<arquivo.png>]

 - pl_mob_cervo_invernos: o cervo prateado das montarias, 1,5×, sem sela à
   vista (o pano vira musgo) e com a galhada de sete idades desenhada aqui.
 - pl_mob_cervo_nu: o mesmo cervo depois que a galhada cai.
 - pl_mob_silvo: o bandoleiro no verde velho dos Vigias, 1,2×.
"""
import colorsys
import json
import sys
from pathlib import Path

from PIL import Image

from build_bosses_v7 import add_aura

ROOT = Path(__file__).resolve().parents[1]
CHARS = ROOT / "assets/chars"
CELL, SIZE, SCALE = 88, 176, 1.5
# Do mais novo ao mais velho: broto, folha, flor, dourado, ferrugem, seco, neve.
AGES = [(138, 178, 92), (72, 128, 70), (190, 122, 138), (204, 160, 76), (164, 84, 50), (112, 92, 78), (204, 210, 214)]
BONE, BONE_DARK, INK = (222, 206, 170), (150, 126, 98), (30, 22, 30)


def coat(p):
    """Pelo prateado puxado para casca de árvore; o pano azul vira musgo."""
    h, s, v = colorsys.rgb_to_hsv(*(c / 255 for c in p[:3]))
    if p[3] == 0 or v < .13 or not .5 < h < .7:
        return p
    r, g, b = colorsys.hsv_to_rgb(.27, .6, v) if s > .5 else colorsys.hsv_to_rgb(.085, s * .9 + .16, v)
    return round(r * 255), round(g * 255), round(b * 255), p[3]


def cloak(p):
    """Capa e couro do bandoleiro no verde gasto dos Vigias; o rosto fica."""
    h, s, v = colorsys.rgb_to_hsv(*(c / 255 for c in p[:3]))
    if p[3] == 0 or v < .07 or v > .9:
        return p
    if .02 < h < .1 and s > .4:
        r, g, b = colorsys.hsv_to_rgb(h, s, min(1, v * 1.35))
    else:
        r, g, b = colorsys.hsv_to_rgb(.33 if v < .3 else .24, .42, min(1, v * 1.7 + .05))
    return round(r * 255), round(g * 255), round(b * 255), p[3]


def limb(px, x, y, dx, dy, n, thick):
    for i in range(n):
        t = thick if i < n * .6 else max(1, thick - 1)
        for k in range(t):
            px[(round(x + dx * i) + (k if abs(dy) >= abs(dx) else 0), round(y + dy * i) + (0 if abs(dy) >= abs(dx) else k))] = BONE if k == 0 else BONE_DARK
    return x + dx * (n - 1), y + dy * (n - 1)


def leaf(px, x, y, color, r=3):
    """Tufo de copa: três bolas tortas, luz em cima à esquerda."""
    x, y = round(x), round(y)
    blobs = [(0, 0, r), (-r, 2, r - 1), (r, 1, r - 1), (1, -r, r - 1)] if r > 2 else [(0, 0, r), (r, 1, r - 1)]
    for bx, by, br in blobs:
        for dy in range(-br, br + 1):
            for dx in range(-br, br + 1):
                if dx * dx + dy * dy <= br * br + 1 and (dx * 7 + dy * 13 + x) % 11 != 0:
                    f = 1.18 if dx + dy < -br * .6 else (.72 if dx + dy > br * .7 else .95)
                    px[(x + bx + dx, y + by + dy)] = tuple(min(255, round(c * f)) for c in color)


def crown(frame, view, sway):
    """Galhada grande por cima da cabeça. `view`: 0 costas, 1 oeste, 2 frente, 3 leste."""
    a = frame.load()
    top = min((y for y in range(SIZE) for x in range(SIZE) if a[x, y][3] > 0), default=60)
    row = [x for y in range(top, top + 14) for x in range(SIZE) if a[x, y][3] > 0]
    cx = (min(row) + max(row)) // 2 if view in (0, 2) else (max(row) - 6 if view == 3 else min(row) + 6)
    base = top + 17
    px = {}
    sides = ((-1, 1.0), (1, 1.0)) if view in (0, 2) else (((-1 if view == 3 else 1), 1.0), ((-1 if view == 3 else 1), .72))
    age = 0
    for n, (s, k) in enumerate(sides):
        lift = 0 if view in (0, 2) else n * 7
        x, y = limb(px, cx + s * 3, base - lift, s * .9 * k, -.62, 20, 3)
        x2, y2 = limb(px, x, y, s * .55 * k, -1, 14, 2)
        tips = [limb(px, cx + s * 9 * k, base - 5 - lift, s * .1, -1, 15, 2),
                limb(px, cx + s * 16 * k, base - 9 - lift, s * .25, -1, 15, 2), (x2, y2),
                limb(px, x, y, s, -.25, 10, 2)]
        for tx, ty in tips:
            leaf(px, tx + sway, ty, AGES[age % 7], 4)
            leaf(px, tx + sway - s * 4, ty + 4, AGES[(age + 1) % 7], 3)
            age += 1
    out = Image.new("RGBA", frame.size)
    o = out.load()
    for (x, y) in px:
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            if (x + dx, y + dy) not in px and 0 <= x + dx < SIZE and 0 <= y + dy < SIZE:
                o[x + dx, y + dy] = (*INK, 255)
    for (x, y), c in px.items():
        if 0 <= x < SIZE and 0 <= y < SIZE:
            o[x, y] = (*c, 255)
    # De costas e de frente a galhada nasce atrás da testa.
    if view == 2:
        out.alpha_composite(frame)
        return out
    frame = frame.copy()
    frame.alpha_composite(out)
    return frame


def stag(name, crowned):
    src = Image.open(ROOT / "assets/mounts/cervo_prateado.png").convert("RGBA")
    src.putdata([coat(p) for p in src.get_flattened_data()])
    # Montarias: 4 linhas de passo e 4 de galope (costas, oeste, frente, leste).
    out = Image.new("RGBA", (SIZE * 9, SIZE * 9))
    big = round(CELL * SCALE)

    def cell(col, line, view, sway):
        fr = src.crop((col * CELL, line * CELL, (col + 1) * CELL, (line + 1) * CELL)).resize((big, big), 0)
        c = Image.new("RGBA", (SIZE, SIZE))
        c.paste(fr, ((SIZE - big) // 2, SIZE - big - 4))
        return crown(c, view, sway) if crowned else c

    for view in range(4):
        for col in range(9):
            out.paste(cell(col, view, view, (0, 1, 1, 0, 0, -1, -1, 0, 0)[col]), (col * SIZE, view * SIZE))
        for col in range(8):
            out.paste(cell(col + 1, view + 4, view, (0, 1, 1, 0, 0, -1, -1, 0)[col]), (col * SIZE, (view + 4) * SIZE))
    fallen = cell(0, 3, 3, 0)
    for col in range(8):
        turned = fallen.rotate(-min(col, 5) * 17, resample=0, center=(SIZE // 2, SIZE - 46))
        out.paste(turned, (col * SIZE, 8 * SIZE))
    save(name, out, {"walk": [0, 0, SIZE, 9, 4], "slash": [0, 4 * SIZE, SIZE, 8, 4], "hurt": [0, 8 * SIZE, SIZE, 8, 1]},
         SIZE / 2 - 4 - (CELL - 66 - 4) * SCALE)
    return out.crop((0, 0, SIZE, SIZE * 9)), out


def save(name, image, anims, foot):
    image.save(CHARS / f"{name}.png")
    data = {"foot": round(foot, 1), "layers": [{"anims": anims, "texture": f"res://assets/chars/{name}.png", "z": 0}],
            "source": "tools/build_chars_bastiao.py"}
    (CHARS / f"{name}.json").write_text(json.dumps(data, indent="\t", sort_keys=True) + "\n", encoding="utf-8")


def silvo():
    base = json.loads((CHARS / "pl_mob_bandit.json").read_text(encoding="utf-8"))
    src = Image.open(CHARS / "pl_mob_bandit.png").convert("RGBA")
    src.putdata([cloak(p) for p in src.get_flattened_data()])
    k, y, plan = 1.2, 0, {}
    for anim, (x0, y0, s, cols, rows) in sorted(base["layers"][0]["anims"].items(), key=lambda e: e[1][1]):
        n = round(s * k)
        plan[anim] = (x0, y0, s, cols, rows, n, y)
        y += n * rows
    out = Image.new("RGBA", (max(p[5] * p[3] for p in plan.values()), y))
    for x0, y0, s, cols, rows, n, top in plan.values():
        for r in range(rows):
            for c in range(cols):
                fr = src.crop((x0 + c * s, y0 + r * s, x0 + (c + 1) * s, y0 + (r + 1) * s)).resize((n, n), 0)
                out.paste(add_aura(fr, (232, 210, 120)), (c * n, top + r * n))
    save("pl_mob_silvo", out, {a: [0, p[6], p[5], p[3], p[4]] for a, p in plan.items()}, float(base["foot"]) * k)
    return out


if __name__ == "__main__":
    first, _ = stag("pl_mob_cervo_invernos", True)
    second, _ = stag("pl_mob_cervo_nu", False)
    man = silvo()
    for arg in sys.argv[1:]:
        if arg.startswith("--preview="):
            big = Image.new("RGBA", (SIZE * 5, SIZE * 3), (104, 132, 84, 255))
            for i, line in enumerate((0, 1, 2, 3, 7)):
                big.alpha_composite(first.crop((0, line * SIZE, SIZE, (line + 1) * SIZE)), (i * SIZE, 0))
                big.alpha_composite(second.crop((0, line * SIZE, SIZE, (line + 1) * SIZE)), (i * SIZE, SIZE))
            big.alpha_composite(man.crop((0, 0, 400, SIZE)), (0, SIZE * 2))
            big.save(arg.split("=", 1)[1])
