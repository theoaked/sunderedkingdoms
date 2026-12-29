"""Folhas das montarias. Uso na raiz do projeto: python tools/build_mounts.py

Entrada: assets/mounts/src/<espécie>.png, arte do PixelLab em células de 80 px.
Linhas: passo (sul, leste, norte) e galope (sul, leste, norte). A coluna 0 é a
pose parada e as 8 seguintes são o ciclo.

Saída:
 - assets/mounts/<montaria>.png: 9 × 8 células. Linhas de passo e depois de
   galope, na ordem do CharacterVisual (cima, esquerda, baixo, direita). As
   pelagens são trocas de paleta: só a arte de seis espécies foi gerada.
 - assets/mounts/icons/<montaria>.png: 32 × 32, de perfil.
 - assets/mounts/mounts.json: posição da sela em cada quadro.

A sela de cada quadro sai da pose parada: um recorte em volta dela é procurado
nos outros quadros, então o cavaleiro sobe e desce com o lombo do animal.
"""
import colorsys
import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
DIR = ROOT / "assets" / "mounts"
CELL = 80
OUT = 88      # célula final: folga para o galope do urso e do lagarto
PAD = (OUT - CELL) // 2
# Linha do chão (sola) dentro da célula, por vista. De perfil o animal pisa
# na linha do personagem; de frente e de costas ele ocupa mais profundidade.
GROUND = {"south": 66, "east": 62, "north": 64}
ROWS = ["north", "west", "south", "east"]
SRC = ["south", "east", "north"]

# Sela na célula de origem (pose parada), por vista: ponto em que fica o
# quadril do cavaleiro. `flank` = meia largura do corpo de frente/costas.
# `behind` = de frente, a cabeça do animal cobre o tronco do cavaleiro.
SPECIES = {
    "horse": {"seat": {"south": (40, 32), "east": (38, 31), "north": (40, 31)}, "flank": 8, "behind": True},
    "stag": {"seat": {"south": (40, 33), "east": (34, 32), "north": (40, 33)}, "flank": 8, "behind": True},
    "camel": {"seat": {"south": (40, 21), "east": (36, 22), "north": (40, 22)}, "flank": 9, "behind": False},
    "wolf": {"seat": {"south": (40, 26), "east": (37, 30), "north": (40, 30)}, "flank": 9, "behind": False},
    "bear": {"seat": {"south": (40, 26), "east": (31, 28), "north": (40, 29)}, "flank": 11, "behind": False},
    "lizard": {"seat": {"south": (38, 31), "east": (35, 32), "north": (40, 34)}, "flank": 9, "behind": False},
}


def hsv(p):
    h, s, v = colorsys.rgb_to_hsv(p[0] / 255, p[1] / 255, p[2] / 255)
    return h * 360, s, v


# Que pixels são pelo e que pixels são tecido, por espécie.
COAT = {
    "horse": lambda h, s, v: v > .1 and 8 < h < 40 and s > .3,
    "stag": lambda h, s, v: v > .13 and (h < 29 or h > 350) and s > .25,
    "camel": lambda h, s, v: v > .13 and 14 < h < 45 and s > .15,
    "wolf": lambda h, s, v: v > .3 and s < .42 and not 0 < h < 60,
    "bear": lambda h, s, v: v > .09 and 5 < h < 45 and s > .15,
    "lizard": lambda h, s, v: v > .13 and 8 < h < 45 and s > .3,
}
CLOTH = {
    "horse": lambda h, s, v: v > .1 and h > 335 and s > .5,
    "stag": lambda h, s, v: v > .13 and 42 < h < 85 and s > .3,
    "camel": lambda h, s, v: v > .2 and (h > 340 or h < 8) and s > .5,
    "wolf": lambda h, s, v: v > .13 and 200 < h < 238 and s >= .42,
    "bear": lambda h, s, v: v > .1 and h > 335 and s > .4,
    "lizard": lambda h, s, v: v > .2 and 150 < h < 200 and s > .3,
}

# Montaria -> espécie, rampa do pelo e rampa do tecido (escuro -> claro).
# Rampa vazia = cores da arte original.
LOOKS = {
    "cavalo_castanho": ("horse", [], []),
    "cavalo_tordilho": ("horse", ["#1d1b1e", "#3a3638", "#5b5658", "#8b8787", "#b9b5b0", "#dedad2"], ["#16301f", "#2b5a37", "#4b8a55"]),
    "cavalo_baio": ("horse", ["#17100b", "#3a2413", "#6b431d", "#b07a34", "#d9a551", "#f0cd85"], ["#14263f", "#24497a", "#4877b0"]),
    "cavalo_negro": ("horse", ["#09090d", "#15151c", "#22222c", "#343543", "#484b5e", "#6c7189"], ["#3d0c12", "#7e1822", "#b02a34"]),
    "egua_teimosa": ("horse", ["#1a1512", "#38302a", "#5a4f45", "#8b7a68", "#ab9a86", "#cbbca6"], ["#3b2a18", "#6d4c28", "#a37a42"]),
    "cavalo_soneca": ("horse", ["#1c1214", "#41292a", "#6b4642", "#98706a", "#bb9990", "#dcc6bc"], ["#1d3a3d", "#356064", "#6b9a98"]),
    "corcel_real": ("horse", ["#241d1c", "#5a4a3c", "#94836c", "#d2cbbd", "#eeeae0", "#ffffff"], ["#1a2a66", "#2f4fae", "#d8b34a"]),
    "corcel_mare": ("horse", ["#0c1a26", "#17384a", "#2a5a6c", "#4f8b96", "#7db9ba", "#bfe6dc"], ["#0f3b3a", "#1d6f66", "#f0c778"]),
    "corcel_estrela": ("horse", ["#0a0a1c", "#161433", "#231f4d", "#332d6b", "#4b4593", "#aaa4f0"], ["#6a3a10", "#d68a2c", "#ffe08a"]),
    "cervo_ruivo": ("stag", [], []),
    "cervo_prateado": ("stag", ["#23252c", "#434852", "#646b77", "#8b94a0", "#aeb7c0", "#d5dce0"], ["#1c2c4c", "#34508a", "#6f8fc4"]),
    "cervo_raizes": ("stag", ["#141d12", "#263a1f", "#3c5a2c", "#5c8040", "#86a857", "#b9d27c"], ["#40230f", "#7a4a1e", "#c98f3e"]),
    "camelo_areia": ("camel", [], []),
    "camelo_escuro": ("camel", ["#140d0a", "#2b1c15", "#46301f", "#64452d", "#7e5a3b", "#9c7550"], ["#3a1546", "#6b2b7c", "#9a4fa8"]),
    "camelo_branco": ("camel", ["#2a231d", "#5a4c3e", "#8f7f69", "#c4b79f", "#e6dcc6", "#f8f3e4"], ["#7a1b1e", "#b8302c", "#e2574a"]),
    "camelo_rei": ("camel", ["#24150a", "#523213", "#85551c", "#bd8429", "#dfad48", "#f7d989"], ["#3b1057", "#6a22a0", "#a64fd8"]),
    "lagarto_ocre": ("lizard", [], []),
    "lagarto_esmeralda": ("lizard", ["#0c1a14", "#17382a", "#23583d", "#328054", "#57ab68", "#a6d67d"], ["#6a3112", "#b5611f", "#e89a3c"]),
    "lagarto_obsidiana": ("lizard", ["#0c0b11", "#1b1a25", "#2c2a3c", "#413d58", "#5f587c", "#ff8a3c"], ["#5a1408", "#c23a12", "#ff9a3c"]),
    "lobo_neve": ("wolf", [], []),
    "lobo_cinza": ("wolf", ["#26282e", "#3e4148", "#565a62", "#747981", "#959aa0", "#b7babd"], ["#3a1a14", "#74301f", "#a8512f"]),
    "lobo_treno": ("wolf", ["#2b221d", "#54443a", "#7b6656", "#a88f78", "#cdb79c", "#efe2cb"], ["#4a1218", "#93232c", "#cc4540"]),
    "lobo_negro": ("wolf", ["#08080e", "#12131d", "#1d1f2e", "#2b2e43", "#3d4260", "#5a6189"], ["#38304f", "#6a5c92", "#a898d0"]),
    "urso_pardo": ("bear", [], []),
    "urso_branco": ("bear", ["#3a3f4a", "#6d7482", "#a1a8b2", "#ccd2d6", "#e9edec", "#ffffff"], ["#14294a", "#264a80", "#4a7ab8"]),
    "urso_noite": ("bear", ["#090b14", "#131a2c", "#1e2a45", "#2c3f63", "#3f5a88", "#6f94c4"], ["#0f4a56", "#1f8c98", "#7fe4e0"]),
}


def rgb(c):
    return tuple(int(c[i:i + 2], 16) for i in (1, 3, 5))


def lum(p):
    return .299 * p[0] + .587 * p[1] + .114 * p[2]


def ramp(colors, t):
    t = max(0., min(1., t)) * (len(colors) - 1)
    # Degraus fixos: a paleta continua curta, sem cores intermediárias.
    return rgb(colors[int(t + .5)])


def recolor(im, species, coat, cloth):
    if not coat and not cloth:
        return im.copy()
    px = list(im.get_flattened_data())
    picks = {}
    span = {}
    for p in set(q for q in px if q[3] > 0):
        h = hsv(p)
        for name, colors, test in (("cloth", cloth, CLOTH[species]), ("coat", coat, COAT[species])):
            if colors and test(*h):
                picks[p] = (name, colors)
                a, b = span.get(name, (999, 0))
                span[name] = (min(a, lum(p)), max(b, lum(p)))
                break
    # As pontas da rampa ignoram os poucos pixels extremos.
    swap = {}
    for p, (name, colors) in picks.items():
        lo, hi = span[name]
        if name == "coat":
            lo, hi = COAT_SPAN.get(species, (lo, hi))
        swap[p] = ramp(colors, (lum(p) - lo) / max(1., hi - lo)) + (p[3],)
    out = Image.new("RGBA", im.size)
    out.putdata([swap.get(p, p) for p in px])
    return out


COAT_SPAN = {"horse": (18, 105), "stag": (28, 150), "camel": (30, 190), "wolf": (80, 252), "bear": (25, 105), "lizard": (25, 150)}


def cell(sheet, row, col):
    return sheet.crop((col * CELL, row * CELL, (col + 1) * CELL, (row + 1) * CELL))


def track(idle, frame, seat):
    """Deslocamento (dx, dy) da sela entre a pose parada e o quadro."""
    x0, y0 = seat[0] - 7, seat[1] - 2
    ref = idle.crop((x0, y0, x0 + 15, y0 + 13)).load()
    f = frame.load()
    best = None
    for dy in range(-6, 8):
        for dx in range(-6, 7):
            cost = abs(dx) * 14 + abs(dy) * 9
            for y in range(13):
                for x in range(15):
                    u, v = x0 + x + dx, y0 + y + dy
                    a = ref[x, y]
                    b = f[u, v] if 0 <= u < CELL and 0 <= v < CELL else (0, 0, 0, 0)
                    if (a[3] > 0) != (b[3] > 0):
                        cost += 180
                    elif a[3] > 0:
                        cost += abs(a[0] - b[0]) + abs(a[1] - b[1]) + abs(a[2] - b[2])
            if best is None or cost < best[0]:
                best = (cost, dx, dy)
    return best[1:]


def assemble(species):
    """(folha 9 × 8 com a arte original, selas por linha e quadro)."""
    src = Image.open(DIR / "src" / f"{species}.png").convert("RGBA")
    info = SPECIES[species]
    out = Image.new("RGBA", (OUT * 9, OUT * 8))
    seats = [None] * 8
    for g in range(2):
        for r, view in enumerate(SRC):
            idle = cell(src, r, 0)
            seat = info["seat"][view]
            dy = PAD + GROUND[view] - idle.getbbox()[3]
            dx = OUT // 2 - seat[0]    # o quadril fica no eixo do personagem
            row = []
            line = []
            for c in range(9):
                f = cell(src, g * 3 + r, c)
                # No galope frontal o peito do cavalo vem 2 px à direita da sela.
                if species == "horse" and view == "south" and g and c:
                    f = f.transform(f.size, Image.Transform.AFFINE, (1, 0, 2, 0, 1, 0))
                mx, my = track(idle, f, seat) if c else (0, 0)
                if view != "east":
                    mx = 0
                im = Image.new("RGBA", (OUT, OUT))
                im.paste(f, (dx, dy))
                row.append(im)
                line.append([OUT // 2 + mx, seat[1] + dy + my])
            smooth(line)
            for target in ([view] if view != "east" else ["east", "west"]):
                k = g * 4 + ROWS.index(target)
                flip = target == "west"
                for c, im in enumerate(row):
                    out.paste(im.transpose(Image.Transpose.FLIP_LEFT_RIGHT) if flip else im, (c * OUT, k * OUT))
                seats[k] = [[OUT - 1 - x if flip else x, y] for x, y in line]
    return out, seats


def smooth(line):
    """Tira saltos de um quadro só no ciclo (colunas 1 a 8)."""
    n = len(line) - 1
    for axis in (0, 1):
        v = [p[axis] for p in line[1:]]
        for i in range(n):
            a, b = v[i - 1], v[(i + 1) % n]
            if abs(v[i] - a) > 2 and abs(v[i] - b) > 2:
                line[i + 1][axis] = round((a + b) / 2)
        # Salto grande que dura mais de um quadro: o recorte se perdeu na
        # manta. Mediana e média de três deixam o balanço contínuo.
        v = [p[axis] for p in line[1:]]
        if max(abs(v[i] - v[i - 1]) for i in range(n)) > 4:
            v = [sorted((v[i - 1], v[i], v[(i + 1) % n]))[1] for i in range(n)]
            for i in range(n):
                line[i + 1][axis] = round((v[i - 1] + v[i] + v[(i + 1) % n]) / 3)


def body(sheet):
    """Centro do corpo em relação à sela, de perfil para a direita (sombra)."""
    y = ROWS.index("east") * OUT
    box = sheet.crop((0, y, OUT, y + OUT)).getbbox()
    return (box[0] + box[2]) // 2 - OUT // 2


def icon(sheet):
    y = ROWS.index("east") * OUT
    im = sheet.crop((0, y, OUT, y + OUT))
    im = im.crop(im.getbbox())
    # Busto: cabeça e pescoço no tamanho original, sem reduzir pixel.
    head = im.crop((max(0, im.width - 30), 0, im.width, min(30, im.height)))
    out = Image.new("RGBA", (32, 32))
    out.alpha_composite(head, (1, 1))
    return out


def build():
    (DIR / "icons").mkdir(exist_ok=True)
    data = {"cell": OUT, "columns": 9, "ground": PAD + GROUND["east"], "species": {}, "looks": {}}
    sheets = {}
    for sp, info in SPECIES.items():
        sheets[sp], seats = assemble(sp)
        data["species"][sp] = {"behind": info["behind"], "flank": info["flank"], "body": body(sheets[sp]), "seats": seats}
    for mid, (sp, coat, cloth) in LOOKS.items():
        im = recolor(sheets[sp], sp, coat, cloth)
        im.save(DIR / f"{mid}.png")
        icon(im).save(DIR / "icons" / f"{mid}.png")
        data["looks"][mid] = sp
    (DIR / "mounts.json").write_text(json.dumps(data, separators=(",", ":")) + "\n", encoding="utf-8", newline="\n")
    print(len(LOOKS), "montarias")


if __name__ == "__main__":
    build()
