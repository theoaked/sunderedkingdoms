"""Monta os cinco templos: a decoração do piso da arte original, um altar reto e as paredes de build_houses.py.

Lê `assets/tiles/src_sacred/temples/` e escreve `assets/tiles/sacred/<cidade>.png`. Pode rodar de novo: a fonte nunca
muda.

Uso: python tools/build_temples.py
"""
import sys
from pathlib import Path
from random import Random

import numpy as np
from PIL import Image, ImageDraw

from build_houses import COLORS, house, room

TILES = Path(__file__).resolve().parents[1] / "assets/tiles"
# Linha de acabamento da cidade em houses_civic.png (`finish` em data/house_furniture.json).
PLACES = {"bastiao": 0, "altarrubra": 3, "porto_bruma": 3, "solmorto": 1, "fortefrio": 2}
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else TILES / "sacred"
SIZE = (12, 11)
DOOR = (5, 10)                  # porta de duas células
FLOOR = (32, 32, 352, 320)      # piso à vista na arte original: x0, y0, x1, y1
CARPET = (164, 220)             # cabe entre os pilares da porta
ALTAR = (150, 15, 238, 78)      # altar e sombra na arte original
PERIOD, CLEAN = 24, 133         # a trama do tapete se repete; linha sem medalhão
STITCH = (32, 24, 40, 16)       # largura das tábuas e lajes, por bioma


def clean_floor(art, material):
    """O mesmo piso, sem enfeites e no tom da arte, até as paredes."""
    w, h = SIZE[0]*32, SIZE[1]*32
    plain = room(w, h, material, Random(183+material*27+SIZE[0]), "bare", 26)
    floor = np.asarray(plain.convert("RGB")).astype(float).copy()
    dx = STITCH[material % 4]
    floor[:, 26-dx if dx < 26 else 0:26] = floor[:, 26 if dx < 26 else dx:26+dx if dx < 26 else 26+dx]
    x0, y0, x1, y1 = FLOOR
    a, b = art[y0+12:y1, x0:x1].reshape(-1, 3), floor[y0+12:y1, x0:x1].reshape(-1, 3)
    near = np.abs(a-b).sum(1) < 30
    for c in range(3):
        k, m = np.polyfit(b[near, c], a[near, c], 1)
        floor[..., c] = floor[..., c]*k + m
    return floor


def altar(sprite, art):
    """Altar reto, no eixo do tapete, com as cores e o símbolo da arte original."""
    def tone(x, y, delta=0):
        return tuple(int(min(255, max(0, c+delta))) for c in art[y, x])

    ink, slab, stone, hollow = tone(158, 30), tone(170, 43), tone(176, 62), tone(175, 55)
    plinth, cloth, hang, gold = tone(190, 28), tone(190, 44), tone(185, 58), tone(181, 44)
    shade = Image.new("RGBA", sprite.size)
    ImageDraw.Draw(shade).rectangle((158, 69, 231, 73), fill=(30, 10, 24, 70))
    ImageDraw.Draw(shade).rectangle((227, 50, 231, 68), fill=(30, 10, 24, 70))
    sprite.alpha_composite(shade)
    d = ImageDraw.Draw(sprite)

    def box(x0, y0, x1, y1, color):
        d.rectangle((x0, y0, x1, y1), fill=color)

    # Corpo: colunas sobre o rodapé.
    box(159, 48, 224, 68, ink)
    box(160, 49, 223, 62, hollow)
    for x in (160, 169, 178, 200, 209, 218):
        box(x, 49, x+5, 62, tuple(c-45 for c in stone))
        box(x+1, 49, x+3, 62, stone)
        box(x+1, 49, x+1, 62, tuple(min(255, c+22) for c in stone))
        box(x, 50, x+5, 50, gold)
    box(160, 62, 223, 67, tuple(max(0, c-34) for c in stone))
    box(160, 62, 223, 63, tuple(min(255, c+16) for c in stone))
    # Tampo e sua borda da frente.
    box(154, 17, 229, 49, ink)
    box(155, 18, 228, 44, slab)
    box(155, 18, 228, 18, tone(170, 43, 18))
    box(155, 45, 228, 48, tone(170, 43, -48))
    box(155, 45, 228, 45, tone(170, 43, 14))
    # Pano, do pedestal até o rodapé.
    box(179, 38, 204, 44, cloth)
    box(179, 45, 204, 65, hang)
    box(178, 46, 178, 65, ink)
    box(205, 46, 205, 65, ink)
    box(178, 66, 205, 66, ink)
    for x in (180, 203):
        box(x, 38, x, 65, gold)
    box(179, 64, 204, 64, gold)
    for y in range(50, 62):
        for x in range(188, 198):
            if max(abs(art[y, x]-art[58, 185])) > 45:
                sprite.putpixel((x-1, y-1), (*tone(x, y), 255))
    # Pedestal da estátua.
    box(173, 20, 210, 41, ink)
    box(174, 21, 209, 35, plinth)
    box(174, 21, 209, 21, tone(190, 28, 26))
    box(174, 36, 209, 40, tone(190, 28, -52))
    box(174, 36, 209, 36, tone(190, 28, 12))
    # Velas em pé, duas de cada lado.
    for x in (163, 220):
        for y in (29, 42):
            box(x-2, y, x+2, y+1, gold)
            box(x-2, y+2, x+2, y+2, tone(170, 43, -60))
            box(x-1, y-6, x+1, y-1, "#f4f1ea")
            box(x+1, y-6, x+1, y-1, "#b9b2ad")
            box(x-1, y-9, x+1, y-7, "#ff8a1f")
            box(x, y-10, x, y-7, "#ffd95c")
            box(x, y-11, x, y-11, "#ff5a2a")


def build(name, material):
    source = Image.open(TILES / "src_sacred/temples" / (name+".png")).convert("RGB")
    art = np.asarray(source).astype(float)
    floor = clean_floor(art, material)
    x0, y0, x1, y1 = FLOOR
    old = floor[y0:ALTAR[3], ALTAR[0]:ALTAR[2]].copy()
    floor[y0:y1, x0:x1] = art[y0:y1, x0:x1]
    # Piso limpo no lugar do altar original e da sombra dele.
    floor[y0:ALTAR[3], ALTAR[0]:ALTAR[2]] = old
    # O tapete segue do altar até a rua, na mesma trama.
    for y in [*range(y0, ALTAR[3]), *range(y1-4, floor.shape[0])]:
        floor[y, CARPET[0]:CARPET[1]] = art[CLEAN + (y-CLEAN) % PERIOD, CARPET[0]:CARPET[1]]
    painted = Image.fromarray(np.clip(floor.round(), 0, 255).astype(np.uint8)).convert("RGBA")
    sprite = house(*SIZE, DOOR, material, "temple", span=2, paint=lambda im: im.paste(painted))
    altar(sprite, art)
    sprite.save(OUT / (name+".png"))


if __name__ == "__main__":
    for name, material in PLACES.items():
        build(name, material)
    print(len(PLACES), "templos")
