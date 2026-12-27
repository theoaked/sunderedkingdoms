"""Mobília das casas, nos estilos das cinco capitais. Uso na raiz do projeto:

    python -B tools/build_furniture.py [--sheets=<pasta>]

Gera assets/tiles/furniture.png e .json, data/items/furniture.json e os
ícones assets/sprites/items/furn_*.png. Só precisa de Pillow e repete
sempre o mesmo resultado. Os volumes são montados em voxel_art.py, de
frente para o sul, e girados para as outras faces.

Para um móvel novo: função em MODELS, linha em CATALOG e nomes em NAMES.
"""
from pathlib import Path
import json
import sys

from PIL import Image, ImageDraw

from voxel_art import LEAN, Volume, mix, noise, ramp

ROOT = Path(__file__).resolve().parents[1]
TILES = ROOT / "assets/tiles"
ICONS = ROOT / "assets/sprites/items"
STYLES = ["bastiao", "altarrubra", "porto_bruma", "solmorto", "fortefrio"]
OAK, WHEAT, NAVY, CEDAR, FROST = STYLES
FACINGS = ["s", "e", "w", "n"]

# Madeira, madeira escura, tecido, tecido claro, segundo tecido, metal, enfeite, pedra.
PALETTES = {
    OAK: "8f5530 5f3622 3d7a46 efe2bd 8b2f33 d6a042 a9cf5c 8b8268",
    WHEAT: "cf9a55 a5632f b53a38 f7e6bd e8b84a 9c7a58 f2c545 b39079",
    NAVY: "3f7391 a07f5f 2b5a94 eef0e6 c8503f e2ae48 dcc290 8796a0",
    CEDAR: "a84c2c 6d2b26 1f918c fbe3b0 c23a56 f3b83c 37c9b6 d6975a",
    FROST: "5e4038 38262c 5c9fd0 eef4f2 3c5590 77869c 95ecff 74819c",
}
NAMES_OF = ["wood", "dark", "cloth", "linen", "second", "metal", "accent", "stone"]
EXTRA = {
    "leaf": "4f8a3a", "fern": "79a83c", "paper": "ecd9a6", "red": "b8322f", "blue": "356bb0",
    "gold": "eeb63f", "violet": "7a4596", "brown": "7a4a30", "iron": "5f6878", "steel": "a9b8c6",
    "clay": "bf6a3f", "glass": "8fd8dc", "bread": "d08a3e", "fur": "b99a7a", "white": "f2f0e4",
    "black": "2c2430", "soot": "3a3038", "rope": "d3b57c", "snow": "e3f3fb", "bone": "e6dcc0",
    "teal": "23858a", "moss": "6b8f3f", "pine": "2f6650", "coal": "4a3340", "brick": "b0533a",
}
INK = {OAK: "2b1a1c", WHEAT: "3b2023", NAVY: "1c2036", CEDAR: "331620", FROST: "1e1a2a"}


def rgb(code):
    return tuple(int(code[i:i + 2], 16) for i in (0, 2, 4))


def ramps(style):
    out = {k: ramp("#" + c) for k, c in EXTRA.items()}
    out |= {k: ramp("#" + c) for k, c in zip(NAMES_OF, PALETTES[style].split())}
    out["fire"] = [rgb(c) for c in "4a1220 7a1c20 a82a1f d24a1e ea6a1e f58c24 ffab35 ffc955 ffe07f fff0b0 fffbe6".split()]
    out["glow"] = [rgb(c) for c in "14345e 1c4f86 2a74ac 3f9bcb 5fc0e0 86dcf0 a8ecf8 c4f5fc dcfbff effdff ffffff".split()]
    return out


class Furniture(Volume):
    def __init__(self, w, h, style):
        super().__init__(w * 32, h * 32, ramps(style), rgb(INK[style]))
        self.style = style
        c = {"a": ("accent", 0), "A": ("accent", 2), "b": ("accent", -2),
             "m": ("metal", 0), "M": ("metal", 3), "n": ("metal", -2),
             "w": ("wood", 0), "W": ("wood", 2), "v": ("wood", -2), "V": ("wood", -4),
             "d": ("dark", 0), "D": ("dark", -2), "e": ("dark", 2),
             "c": ("cloth", 0), "C": ("cloth", 2), "x": ("cloth", -2),
             "l": ("linen", 0), "L": ("linen", 1), "k": ("linen", -2),
             "s": ("second", 0), "S": ("second", 2), "t": ("second", -2),
             "g": ("gold", 0), "G": ("gold", 3), "h": ("gold", -2),
             "i": ("iron", 0), "I": ("steel", 1), "j": ("iron", -3), "#": ("black", -1),
             "r": ("red", 0), "R": ("red", 2), "p": ("paper", 0), "P": ("paper", 2), "o": ("rope", 0), "O": ("rope", -2)}
        self.key = c

    def wood(self, *a, lvl=0, grain="x", plank=0, seed=0, mat="wood"):
        self.box(*a, mat, lvl, grain, plank, seed)

    def mark(self, x, z, name, face="s"):
        self.front(x, z, MOTIFS[name], self.key, face)


MOTIFS = {
    "leaf": ["...A...", "..aAa..", ".aaAaab", "..aAab.", ".aaAaab", "..aAab.", "...b...", "...b..."],
    "wheat": ["...A...", "..aAa..", "a..a..a", "aA.a.Aa", ".aAaAa.", "a.aAa.a", ".aAaAa.", "..aab..", "...b...", "...b..."],
    "anchor": ["..mMm..", "..m.m..", "..mmm..", ".MMmmm.", "...m...", "m..m..m", "Mm.m.mm", ".Mmmmn.", "...n..."],
    "tile": ["...a...", "..aAa..", ".aAgAa.", "aAgGgAa", ".aAgAa.", "..aAa..", "...a..."],
    "flake": ["...a...", "a..A..a", ".a.A.a.", "..aAa..", "aAAAAAa", "..aAa..", ".a.A.a.", "a..A..a", "...a..."],
}
EMBLEM = dict(zip(STYLES, ["leaf", "wheat", "anchor", "tile", "flake"]))


# ------------------------------------------------------------ peças comuns

def post(v, x, y, top, big=False):
    """Pilar de canto da cidade: é o detalhe que mais identifica o estilo."""
    s = v.style
    if s == OAK:
        v.wood(x - 2, y - 2, 0, x + 2, y + 2, top, grain="z")
        v.wood(x - 3, y - 3, top - 2, x + 3, y + 3, top - 1, lvl=1)
        for z in range(3, top - 4, 2):
            v.front_at(x, z, "wood", -3)
        v.ball(x, y, top + 2, 2.4, 2.4, 2.6, "leaf", 1)
        v.ball(x, y, top, 2.8, 2.8, 1.4, "dark", 1)
    elif s == WHEAT:
        for z in range(top + 1):
            r = 2.6 - 0.9 * (z % 8 in (3, 4, 5))
            v.cyl(x, y, z, z, r, "wood", 1)
        v.cyl(x, y, 0, top, 1.7, "wood", 0, bands={z: ("dark", 0) for z in range(2, top, 8)})
        v.ball(x, y, top + 2, 2.6, 2.6, 2.6, "wood", 1)
    elif s == NAVY:
        v.cyl(x, y, 0, top, 2.5, "wood", 0)
        for z0 in (3, top - 6):
            for z in range(z0, z0 + 5):
                v.cyl(x, y, z, z, 3.1, "rope", 0 if z % 2 else -2)
        v.cyl(x, y, top, top + 2, 2.8, "metal", 1)
    elif s == CEDAR:
        v.cyl(x, y, 0, top, 1.9, "wood", 0, bands={z: ("gold", 1) for z in (1, 2, top - 5, top - 1)})
        v.ball(x, y, top + 2, 2.6, 2.6, 2.2, "gold", 0)
        v.cyl(x, y, top + 4, top + 6, 0.9, "gold", 2)
    else:
        r = 3.6 if big else 3.1
        v.cyl(x, y, 0, top, r, "wood", 0, cap="fur")
        for z in range(1, top, 1):
            if noise(x, y, z) < 60:
                v.front_at(int(x) - 1 + z % 3, z, "wood", -2)
        for z in (2, 3, top - 4, top - 3):
            v.cyl(x, y, z, z, r + .5, "iron", 1 if z % 2 else -1)


def legs(v, x0, y0, x1, y1, top):
    s = v.style
    for x in (x0, x1):
        for y in (y0, y1):
            if s == OAK:
                v.wood(x - 2, y - 2, 0, x + 2, y + 2, top, grain="z", lvl=-1)
                v.box(x - 3, y - 3, 0, x + 3, y + 3, 1, "dark")
            elif s == WHEAT:
                for z in range(top + 1):
                    v.cyl(x, y, z, z, 2.4 - 0.9 * (z % 7 in (2, 3)), "wood", 0)
            elif s == NAVY:
                v.cyl(x, y, 0, top, 2.4, "dark", 0)
                for z in range(4, 8):
                    v.cyl(x, y, z, z, 2.9, "rope", 0 if z % 2 else -2)
            elif s == CEDAR:
                v.cyl(x, y, 0, top, 1.2, "wood", 0, r1=2.6, bands={0: ("gold", 0), 1: ("gold", 1), top - 1: ("gold", 0)})
            else:
                v.cyl(x, y, 0, top, 2.9, "wood", 0)
                v.cyl(x, y, 3, 4, 3.4, "iron", 0)


def slab(v, x0, y0, z, x1, y1, thick=2):
    """Tampo com a borda própria do estilo."""
    s = v.style
    if s == OAK:
        v.wood(x0, y0, z, x1, y1, z + thick, plank=8, grain="x", lvl=1)
        for x in range(x0 + 2, x1 - 1, 4):
            v.front(x, z + thick - 1, ["Vv"], v.key)
            v.front(x, z + thick - 1, ["Vv"], v.key, "n")
    elif s == WHEAT:
        v.wood(x0, y0, z, x1, y1, z + thick, plank=6, grain="x", lvl=1)
        for x in (x0, x1):
            v.wood(x, y0, z, x, y1, z + thick, grain="y", lvl=-1)
    elif s == NAVY:
        v.wood(x0, y0, z, x1, y1, z + thick, plank=5, grain="x", mat="dark", lvl=1)
        v.box(x0, y0, z, x1, y0, z + thick, "wood")
        v.box(x0, y1, z, x1, y1, z + thick, "wood")
        v.box(x0, y0, z, x0, y1, z + thick, "wood", 1)
        v.box(x1, y0, z, x1, y1, z + thick, "wood", 1)
        for x, y in ((x0, y0), (x1, y0), (x0, y1), (x1, y1)):
            v.box(max(x0, x - 1), max(y0, y - 1), z, min(x1, x + 1), min(y1, y + 1), z + thick, "metal", 1)
    elif s == CEDAR:
        v.wood(x0, y0, z, x1, y1, z + thick, grain="x")
        for x in range(x0, x1 + 1):
            v.front_at(x, z + thick - 1, "gold", 1 if x % 3 else -2)
            v.front_at(x, z + thick - 1, "gold", 1 if x % 3 else -2, "n")
        for x in range(x0 + 2, x1 - 1):
            for y in (y0 + 2, y1 - 2):
                v.top_at(x, y, "accent" if x % 4 < 2 else "gold", 0)
        for y in range(y0 + 2, y1 - 1):
            for x in (x0 + 2, x1 - 2):
                v.top_at(x, y, "accent" if y % 4 < 2 else "gold", 0)
    else:
        v.wood(x0, y0, z, x1, y1, z + thick, plank=9, grain="x", lvl=1)
        for x in (x0 + 4, x1 - 5):
            v.box(x, y0, z, x + 1, y1, z + thick, "iron", 0)
            for y in range(y0 + 2, y1, 6):
                v.top_at(x, y, "steel", 2)


def carcass(v, x0, y0, z0, x1, y1, z1):
    """Corpo de armário, estante ou balcão."""
    s = v.style
    if s == FROST:
        v.wood(x0, y0, z0, x1, y1, z1, grain="x", plank=6)
        for y in (y0 + 1, y1 - 1):
            for x in (x0 + 1, x1 - 1):
                v.cyl(x, y, 0, z1 + 1, 2.8, "wood", 0, cap="fur")
    elif s == NAVY:
        v.wood(x0, y0, z0, x1, y1, z1, grain="z", plank=6)
        v.wood(x0, y0, z0, x1, y1, z0 + 1, mat="dark", grain="x")
        v.wood(x0, y0, z1 - 1, x1, y1, z1, mat="dark", grain="x", lvl=1)
    else:
        v.wood(x0, y0, z0, x1, y1, z1, grain="z", plank=8 if s == OAK else 7)
        v.wood(x0, y0, z0, x1, y1, z0 + 1, mat="dark", grain="x")


def crown(v, x0, x1, y0, y1, z):
    """Remate no alto de móveis altos."""
    s, mid = v.style, (x0 + x1) // 2
    if s == OAK:
        v.wood(x0 - 2, y0 - 1, z, x1 + 2, y1 + 2, z + 2, lvl=1)
        for x in range(mid - 11, mid + 12):
            t = abs(x - mid) / 11
            v.box(x, y1 - 1, z + 3, x, y1 + 1, z + 3 + round(5 * (1 - t * t) ** .5), "wood", 0)
        v.mark(mid - 3, z + 8, "leaf")
        for x in (x0, x1):
            v.ball(x, y1, z + 5, 2.4, 2.4, 2.8, "leaf", 1)
    elif s == WHEAT:
        v.wood(x0 - 2, y0 - 1, z, x1 + 2, y1 + 2, z + 1, lvl=1)
        for x in range(x0, x1 + 1):
            if (x - x0) % 6 < 3:
                v.front_at(x, z, "cloth", 1)
        v.box(x0 + 6, y0 + 3, z + 2, x0 + 20, y1 - 3, z + 8, "bread", 0)
        for z1 in range(z + 2, z + 9):
            for x in range(x0 + 6, x0 + 21):
                v.front_at(x, z1, "bread", 1 if (x + z1) % 4 < 2 else -2)
        v.ball(x0 + 13, (y0 + y1) // 2, z + 8, 6, 4, 3, "linen", 0)
        v.ball(x1 - 9, (y0 + y1) // 2, z + 6, 5, 5, 5, "clay", 0)
        v.cyl(x1 - 9, (y0 + y1) // 2, z + 9, z + 12, 2, "clay", 1, r1=3)
    elif s == NAVY:
        v.wood(x0 - 1, y0 - 1, z, x1 + 1, y1 + 1, z + 1, mat="dark", lvl=1)
        v.roll(x0 + 1, x1 - 1, y1 + 1, z + 1.5, 1.8, 1.8, "rope", 0)
        for x in range(x0 + 1, x1, 3):
            for zz in range(z, z + 4):
                v.tint(x + (zz - z) % 3, y1 + 1, zz, -2)
                v.tint(x + (zz - z) % 3, y1 + 2, zz, -2)
        for k in range(3):
            v.roll(x0 + 8 + k * 2, x0 + 26 - k * 2, (y0 + y1) / 2 + (k - 1) * 4, z + 4 + (k == 1) * 3, 2.2, 2.2, "paper", 0)
    elif s == CEDAR:
        v.wood(x0 - 2, y0 - 1, z, x1 + 2, y1 + 2, z + 1, lvl=1)
        for x in range(x0 - 2, x1 + 3):
            v.front_at(x, z + 1, "gold", 1)
            if x % 4 == 0:
                v.box(x, y1 + 2, z + 2, x + 1, y1 + 2, z + 3, "gold", 0)
        for x, r in ((x0 + 3, 2.6), (mid, 4.4), (x1 - 3, 2.6)):
            v.ball(x, y1 - 4, z + 2 + r, r, r, r, "cloth" if x == mid else "gold", 0)
            v.cyl(x, y1 - 4, z + 2 + 2 * r, z + 5 + 2 * r, 0.9, "gold", 2)
    else:
        v.wood(x0 - 2, y0, z, x1 + 2, y1 + 2, z + 2, lvl=0)
        # Galhada e pele jogada por cima.
        for x in range(x0 + 3, x0 + 21):
            for y in range(y0 + 1, y1 + 4):
                n = noise(x, y // 3, 6)
                if min(x - x0 - 3, x0 + 20 - x) >= n % 2:
                    v.vox[x, y, z + 3] = ("white", -2 if n < 50 else 0, None)
            for k in range(3 + noise(x, 7) % 4):
                v.vox[x, y1 + 3, z + 2 - k] = ("white", -1 if x % 3 else 0, None)
        antlers(v, mid + 10, y1 - 1, z + 3)


def antlers(v, x, y, z):
    v.box(x - 2, y - 1, z, x + 2, y, z + 3, "bone", -1)
    for side in (-1, 1):
        for i in range(9):
            h = z + 2 + i * i // 11
            v.box(x + side * (2 + i), y, h, x + side * (2 + i), y, h + 1, "bone", 1)
        for i, n in ((4, 3), (7, 4)):
            h = z + 2 + i * i // 11
            v.box(x + side * (2 + i), y, h, x + side * (2 + i), y, h + n, "bone", 2)


# ------------------------------------------------------------------ camas

def bed(v):
    s, W = v.style, v.w
    a, b = 3, W - 4
    mid = W // 2 - 0.5
    low = s == CEDAR
    base = 5 if low else 8
    top = {OAK: 21, WHEAT: 20, NAVY: 17, CEDAR: 15, FROST: 19}[s]
    # Estrado, cabeceira ao norte e pé ao sul.
    v.wood(a + 1, 5, base - 4, b - 1, 59, base - 1, grain="y", lvl=-1)
    if s == OAK:
        for x in range(a, b + 1):
            t = abs(x - mid) / (mid - a)
            h = top + round(6 * max(0, 1 - t * t) ** .5)
            v.wood(x, 3, 4, x, 6, h, grain="z", lvl=0)
            v.box(x, 2, h, x, 7, h + 1, "wood", 2)
        v.wood(a, 58, 3, b, 60, 11, grain="x")
        v.box(a, 57, 11, b, 61, 12, "wood", 1)
        for x in range(a + 5, b - 9, 11):
            v.mark(x, 11, "leaf")
        for m in ([W // 2 - 4] if W < 40 else [W // 2 - 14, W // 2 + 7]):
            v.mark(m, top + 3, "leaf")
    elif s == WHEAT:
        for x in range(a + 3, b - 2, 5):
            v.cyl(x + .5, 5, 6, top - 1, 1.4, "wood", 0)
        for z in (top - 1, 9):
            v.wood(a, 3, z, b, 6, z + 2, lvl=1)
        m = W // 2 - 6
        v.wood(m, 4, 10, m + 10, 6, top + 4, lvl=0, grain="z")
        v.mark(m + 2, top + 3, "wheat")
        v.wood(a, 58, 9, b, 60, 11, lvl=1)
        v.wood(a, 58, 3, b, 60, 5)
        for x in range(a + 3, b - 2, 5):
            v.cyl(x + .5, 59, 5, 9, 1.2, "wood", 0)
    elif s == NAVY:
        # Casco: popa alta e proa em curva, com cabo de amarração.
        for x in range(a, b + 1):
            t = abs(x - mid) / (mid - a)
            v.wood(x, 3 + round(2 * t), 2, x, 6, top + round(4 * t * t), grain="x", plank=4)
            v.box(x, 3 + round(2 * t), top + round(4 * t * t), x, 7, top + 1 + round(4 * t * t), "dark", 2)
            y = 60 + round(2 * (1 - t * t))
            v.wood(x, 57, 1, x, y - 1, 9 + round(3 * (1 - t * t)), grain="x", plank=4)
            v.box(x, 57, 10 + round(3 * (1 - t * t)), x, y, 11 + round(3 * (1 - t * t)), "dark", 2)
        v.mark(W // 2 - 4, top - 1, "anchor")
        for x in (a, b):
            for z in range(1, 6):
                v.wood(x, 6, z, x, 58, z, plank=0, lvl=z % 3 - 1)
            for y in range(7, 57):
                v.box(x, y, 8, x, y, 9, "rope", 0 if y % 3 else -3)
    elif s == CEDAR:
        for x in range(a, b + 1):
            t = abs(x - mid) / (mid - a)
            h = top + round(9 * (1 - t) ** 1.3)
            v.wood(x, 3, 2, x, 5, h, grain="z", lvl=0)
            v.box(x, 3, h, x, 6, h + 1, "gold", 1)
        for x in range(a + 2, b - 1):
            for z in range(9, top - 1):
                if (x + z) % 4 == 0 or (x - z) % 4 == 0:
                    v.front_at(x, z, "gold", 0)
                else:
                    v.front_at(x, z, "dark", -2)
        v.mark(W // 2 - 4, top + 6, "tile")
        v.wood(a, 57, 0, b, 60, 6, lvl=0)
        for x in range(a, b + 1):
            v.front_at(x, 5, "gold", 1)
            v.front_at(x, 1, "gold", -1)
            v.front(x, 4, ["A", "a", "b"] if x % 4 < 2 else ["g", "h", "g"], v.key)
        for x in (a, b):
            for y in range(6, 57):
                v.box(x, y, 1, x, y, 4, "wood", 0)
    else:
        for z in (6, 11, 16):
            v.roll(a, b, 5, z, 2.6, 2.6, "wood", 0, grain=True)
        for z in (3, 8):
            v.roll(a, b, 59, z, 2.4, 2.4, "wood", 0, grain=True)
        antlers(v, W // 2, 5, top)
    if s in (OAK, WHEAT, FROST):
        for x in (a, b):
            post(v, x, 5, top, True)
            post(v, x, 59, 12, True)
            v.wood(x - 1 if x > a else x, 7, 4, x if x > a else x + 1, 57, 8, grain="y")
    elif s == NAVY:
        for x in (a + 1, b - 1):
            post(v, x, 59, 10)
    # Colchão, lençol e travesseiros.
    m0, m1 = a + 2, b - 2
    v.box(m0, 7, base, m1, 57, base + 3, "linen", -1)
    v.box(m0 + 1, 7, base + 4, m1 - 1, 57, base + 4, "linen", 0)
    spots = [(W / 2 - .5, 9.5)] if W < 40 else [(W / 2 - 13.5, 10.5), (W / 2 + 12.5, 10.5)]
    for x, r in spots:
        if s == CEDAR:
            v.ball(x, 11, base + 6, r + 1, 4, 5, "second", 0)
            v.ball(x - 4, 15, base + 6, r - 3, 4, 4.4, "cloth", 1)
            v.ball(x + 5, 17, base + 6, 5, 3.6, 4, "gold", 0)
            v.top_at(int(x) - 4, 15, "gold", 2)
        else:
            v.ball(x, 13, base + 5, r, 5, 3.6, "linen", 0)
            v.ball(x - r + 1, 9, base + 5, 1.6, 1.6, 2, "linen", 1)
            v.ball(x + r - 1, 9, base + 5, 1.6, 1.6, 2, "linen", 0)
    q = base + 6
    y0 = 24 if s == CEDAR else 22
    for y in range(y0, 58):
        for x in range(a, b + 1):
            edge = min(x - a, b - x)
            h = q - (2 if edge == 0 else 1 if edge == 1 else 0)
            fold = -1 if noise(x // 5, (y + x) // 9, 5) < 38 else 0
            for z in range(base - 2 + (y % 5 == 0), h + 1):
                v.vox[x, y, z] = ("cloth", fold, None)
    quilt(v, a, b, y0, 57, q)
    v.point("sleep", mid, 14, base + 6)


def quilt(v, a, b, y0, y1, z):
    s, W = v.style, v.w
    if s != CEDAR:
        # Dobra do lençol sobre a manta.
        for x in range(a, b + 1):
            for y in range(y0, y0 + 5):
                h = z + (0 if min(x - a, b - x) == 0 else 1)
                v.vox[x, y, h] = ("linen", 0 if y > y0 else 1, None)
    if s == OAK:
        for x in range(a + 2, b - 1):
            for y in (y0 + 7, y1 - 2):
                v.top_at(x, y, "gold", 0)
            v.top_at(x, y1 - 5, "accent", -1 if x % 3 else 1)
        for j, y in enumerate(range(y0 + 10, y1 - 12, 10)):
            for x in range(a + 4 + (j % 2) * 5, b - 8, 11):
                v.top(x, y, MOTIFS["leaf"], v.key)
    elif s == WHEAT:
        # Colcha de retalhos.
        for x in range(a, b + 1):
            for y in range(y0 + 5, y1 + 1):
                i, j = (x - a) // 6, (y - y0 - 5) // 6
                u, w = (x - a) % 6, (y - y0 - 5) % 6
                mat, l = [("cloth", 0), ("linen", 0), ("cloth", -1), ("second", 0)][(i + 2 * j) % 4]
                if u == 0 or w == 0:
                    l -= 2
                elif mat != "linen" and (u, w) in ((3, 2), (3, 4), (2, 3), (4, 3)):
                    mat, l = "linen", 0
                elif mat == "linen" and (u, w) == (3, 3):
                    mat, l = "cloth", 0
                v.top_at(x, y, mat, l)
    elif s == NAVY:
        for x in range(a, b + 1):
            for y in range(y0 + 5, y1 + 1):
                if (y - y0) % 9 in (6, 7):
                    v.top_at(x, y, "linen", 0)
        c = W // 2 - 4
        for x in range(c - 3, c + 10):
            for y in range(y0 + 12, y0 + 27):
                if (x - c - 3) ** 2 + (y - y0 - 19) ** 2 <= 46:
                    v.top_at(x, y, "cloth", 0)
                elif (x - c - 3) ** 2 + (y - y0 - 19) ** 2 <= 56:
                    v.top_at(x, y, "gold", 1)
        v.top(c, y0 + 15, MOTIFS["anchor"], {**v.key, "m": ("linen", 0), "M": ("linen", 1), "n": ("linen", -1)})
    elif s == CEDAR:
        for x in range(a, b + 1):
            for y in range(y0, y1 + 1):
                e = min(x - a, b - x, y - y0, y1 - y)
                if e in (2, 4):
                    v.top_at(x, y, "gold", 1 if e == 2 else -1)
                elif e == 3:
                    v.top_at(x, y, "second", 0)
                elif e > 5:
                    p = (abs((x - a) % 10 - 5) + abs((y - y0) % 10 - 5))
                    if p == 5:
                        v.top_at(x, y, "gold", -1)
                    elif p < 2:
                        v.top_at(x, y, "linen", 0)
        for x in range(a + 1, b, 3):
            v.front_at(x, z - 6, "gold", 2)
            v.front_at(x, z - 7, "gold", 0)
    else:
        # Pele felpuda sobre a manta azul.
        for x in range(a, b + 1):
            v.top_at(x, y0 + 6, "second", 0)
            if x % 4 < 2:
                v.top_at(x, y0 + 7, "accent", 0)
                v.top_at(x, y0 + 9, "accent", -1)
        for x in range(a - 1, b + 2):
            edge = noise(x, 3) % 3
            for y in range(y0 + 12 + edge, y1 + 1):
                h = z + 1 + (min(x - a, b - x) > 1)
                n = noise(x, y // 3 + (x % 2), 8)
                lvl = -2 if n < 50 else 1 if n > 190 else 0
                for zz in range(z - 6 + noise(x, y, 1) % 3, h + 1):
                    v.vox[x, y, zz] = ("fur", lvl, None)
            for k in range(noise(x, 9) % 3 + 1):
                v.vox[x, y1 + 1, z - 5 + k] = ("fur", 1, None)
        for x in range(a + 4, b - 3):
            for y in range(y0 + 17, y1 - 2):
                if abs(x - W // 2) < 3 + noise(y, 4) % 2:
                    v.top_at(x, y, "brown", 0 if noise(x, y) > 60 else 1)


# ---------------------------------------------------------------- guardar

def wardrobe(v):
    s = v.style
    x0, x1, y0, y1, top = 5, 58, 11, 26, 37
    carcass(v, x0, y0, 3, x1, y1, top)
    for x in (x0 + 2, x1 - 2):
        for y in (y0 + 2, y1 - 2):
            v.box(x - 2, y - 2, 0, x + 2, y + 2, 2, "dark")
    crown(v, x0, x1, y0, y1, top + 1)
    for k, d0 in enumerate((x0 + 3, 33)):
        d1 = d0 + 21
        for x in range(d0, d1 + 1):
            for z in range(6, top - 1):
                e = min(x - d0, d1 - x, z - 6, top - 2 - z)
                if s == CEDAR:
                    cx = (d0 + d1) / 2
                    arch = 22 + 8 * max(0, 1 - ((x - cx) / 8) ** 2) ** .5
                    if e == 0:
                        v.front_at(x, z, "gold", 0)
                    elif abs(x - cx) <= 8 and 9 <= z <= arch:
                        rim = abs(x - cx) > 7 or z == 9 or z > arch - 1
                        lat = (x + z) % 4 == 0 or (x - z) % 4 == 0
                        v.front_at(x, z, "gold" if rim else "wood" if lat else "accent", 1 if rim or lat else -4)
                    else:
                        v.front_at(x, z, "wood", 0 if (x + z) % 5 else -1)
                elif s == NAVY:
                    r = (x - (d0 + d1) / 2) ** 2 + (z - 26) ** 2
                    if e == 0:
                        v.front_at(x, z, "dark", 1)
                    elif r <= 20:
                        v.front_at(x, z, "glass", -3 + (x - z + 60) % 7 // 3)
                    elif r <= 40:
                        v.front_at(x, z, "metal", 1 if r < 32 else -1)
                    elif z in (10, 11):
                        v.front_at(x, z, "linen", -1)
                elif s == WHEAT:
                    if e == 0:
                        v.front_at(x, z, "wood", -3)
                    elif e == 1:
                        v.front_at(x, z, "wood", 2)
                    elif e == 3:
                        v.front_at(x, z, "cloth", 0)
                    elif e > 3:
                        v.front_at(x, z, "linen", -1 if noise(x, z // 3) > 50 else -2)
                elif s == OAK:
                    if e in (0, 4):
                        v.front_at(x, z, "wood", -3)
                    elif e in (1, 5):
                        v.front_at(x, z, "wood", 2)
                else:
                    if e == 0:
                        v.front_at(x, z, "wood", -4)
                    elif z in (11, 12, 30, 31) and (x - d0 < 15) == (k == 0):
                        v.front_at(x, z, "iron", 1 if z in (12, 31) else -2)
        if s == OAK:
            v.mark(d0 + 8, 29, "leaf")
            v.mark(d0 + 8, 18, "leaf")
        elif s == WHEAT:
            v.mark(d0 + 8, 27, "wheat")
        elif s == FROST:
            v.mark(d0 + 7, 26, "flake")
        hx = d1 - 2 if k == 0 else d0 + 1
        v.front(hx, 21, ["GG", "gg", "hh"], v.key) if s != FROST else v.front(hx, 22, ["II", "ii", "jj", "ii"], v.key)


def chest(v, frame):
    s = v.style
    x0, x1, y0, y1, h = 3, 28, 11, 26, 11
    mat = {OAK: "wood", WHEAT: "cloth", NAVY: "wood", CEDAR: "wood", FROST: "wood"}[s]
    trim, tl = {OAK: ("metal", 0), WHEAT: ("wood", 1), NAVY: ("metal", 0), CEDAR: ("gold", 0), FROST: ("iron", 1)}[s]
    v.wood(x0, y0, 1, x1, y1, h, plank=5, grain="x", mat=mat)
    v.box(x0 - 1, y0 - 1, 0, x1 + 1, y1 + 1, 1, "dark")
    bands = (x0, x0 + 1, x1 - 1, x1) if s in (OAK, WHEAT, NAVY) else (x0 + 4, x0 + 5, x1 - 5, x1 - 4)
    for x in bands:
        v.box(x, y0, 1, x, y1, h, trim, tl + (x % 2) - 1)
    v.box(x0, y0, h, x1, y1, h, trim, tl)
    if s == NAVY:
        for x in (x0 - 1, x1 + 1):
            for y in range(13, 21):
                z = 5 + (y in (13, 20)) * 2 + (y in (14, 19))
                v.box(x, y, z, x, y, z + 1, "rope", 0 if y % 2 else -2)
    if s == WHEAT:
        for x in (x0 + 5, x0 + 14):
            v.front(x, 8, [".l.l.", "lAlAl", ".lll.", "..l.."], v.key)
    if s == CEDAR:
        for x in range(x0 + 7, x1 - 6):
            for z in range(2, 9):
                v.front_at(x, z, "cloth", 0 if (x + z) % 4 and (x - z) % 4 else 2)
    if s == OAK:
        for x in (x0 + 4, x0 + 16):
            v.front(x, 8, ["..A..", ".aAa.", "aaAab", ".aAb.", "..b.."], v.key)
    if s == FROST:
        for z in (3, 8):
            for x in range(x0 + 8, x1 - 7, 4):
                v.front_at(x, z, "steel", 2)
    rise = {OAK: 8, WHEAT: 4, NAVY: 7, CEDAR: 9, FROST: 6}[s]
    if frame == 0:
        cy = (y0 + y1) / 2
        if s == WHEAT:
            v.wood(x0 - 1, y0 - 1, h + 1, x1 + 1, y1 + 1, h + 4, lvl=1, plank=6)
            v.front(x0 + 6, h + 3, ["cc..cc..cc..cc"], v.key)
        else:
            v.roll(x0, x1, cy, h + 1, (y1 - y0) / 2 + .6, rise, mat, 0, grain=True, plank=6, half=True)
            for x in bands:
                v.roll(x, x, cy, h + 1, (y1 - y0) / 2 + 1.2, rise + .8, trim, tl, half=True)
        if s == CEDAR:
            for x in range(x0 + 7, x1 - 6):
                for y in range(y0, y1 + 1):
                    if (x + y) % 6 == 0 or (x - y) % 6 == 0:
                        v.top_at(x, y, "gold", 0)
        if s == FROST:
            for x in range(9, 23):
                for y in range(y0, y1 + 1):
                    n = noise(x, y // 2)
                    if 1 < min(x - 8, 23 - x) + n % 3:
                        z = max((q for q in range(h, h + 12) if (x, y, q) in v.vox), default=h)
                        v.vox[x, y, z + 1] = ("white", -1 if n < 70 else 1, None)
    else:
        v.box(x0 + 2, y0 + 2, h - 1, x1 - 2, y1 - 2, h, "black", -1)
        v.cut(x0 + 2, y0 + 2, h, x1 - 2, y1 - 2, h)
        for x, y, m in ((9, 16, "gold"), (13, 19, "red"), (17, 16, "gold"), (22, 20, "accent"), (12, 22, "paper")):
            v.ball(x, y, h - 1, 3, 2.4, 2, m, 0)
        # Tampa em pé, com o forro à mostra.
        v.wood(x0, y0 - 2, h + 1, x1, y0 + 1, h + 15, mat=mat, plank=5)
        for x in bands:
            v.box(x, y0 - 3, h + 1, x, y0 + 2, h + 16, trim, tl)
        v.box(x0, y0 - 2, h + 15, x1, y0 + 2, h + 16, trim, tl + 1)
        for x in range(x0 + 3, x1 - 2):
            for z in range(h + 3, h + 14):
                v.front_at(x, z, "cloth" if s != WHEAT else "linen", -1 if (x + z) % 5 else -3)
    if frame == 0:
        for r in range(3):
            v.box(14, y1 + 1, h - 3, 17, y1 + 1, h + 1, "metal", 1)
        v.front(14, h + 1, ["MMMm", "M##m", "m##n", "mnnn"], v.key)


def bookshelf(v):
    s = v.style
    x0, x1, y0, y1, top = 4, 59, 12, 26, 37
    carcass(v, x0, y0, 0, x1, y1, top)
    crown(v, x0, x1, y0, y1, top + 1)
    levels = [(4, 17), (21, 34)]
    books = {OAK: ["leaf", "second", "brown", "bread", "moss"], WHEAT: ["cloth", "gold", "brown", "paper", "clay"],
             NAVY: ["blue", "teal", "red", "paper", "cloth"], CEDAR: ["cloth", "second", "gold", "violet", "clay"],
             FROST: ["blue", "iron", "violet", "second", "brown"]}[s]
    for n, (z0, z1) in enumerate(levels):
        v.cut(x0 + 4, y0 + 7, z0, x1 - 4, y1, z1)
        for x in range(x0 + 4, x1 - 3):
            for z in range(z0, z1 + 1):
                v.vox[x, y0 + 6, z] = ("dark", -4, None)
        v.box(x0 + 3, y0 + 7, z0 - 2, x1 - 3, y1 + 1, z0 - 1, "wood", 1)
        x = x0 + 5
        k = 0
        # Um enfeite por prateleira, em lugar diferente.
        spot = x0 + 9 + (noise(n, STYLES.index(s), 5) % 3) * 13
        while x < x1 - 6:
            r = noise(n, k, STYLES.index(s), 77)
            k += 1
            if r < 40:
                x += 2
                continue
            if x >= spot:
                trinket(v, x + 4, y1 - 4, z0, n)
                x += 10
                spot = 99
                continue
            w = 2 + r % 3
            h = 8 + (r >> 3) % 4
            m = books[(r >> 2) % 5]
            v.box(x, y0 + 7, z0, x + w - 1, y1 - 1, z0 + h, m, 0)
            for z in range(z0, z0 + h + 1):
                v.front_at(x, z, m, 2)
                if w > 2:
                    v.front_at(x + w - 1, z, m, -2)
            v.front(x, z0 + h - 1, ["G" * w], v.key)
            if h > 8:
                v.front(x, z0 + 2, ["g" * w], v.key)
            x += w


def trinket(v, x, y, z, n):
    s = v.style
    if s == OAK:
        v.cyl(x, y, z, z + 3, 2.2, "clay", 0, r1=2.8)
        v.ball(x, y, z + 5, 3.4, 3, 2.4, "leaf", 1)
        v.ball(x + 1, y + 1, z + 5, 1.5, 1.8, 1.8, "fern", 1)
    elif s == WHEAT:
        v.ball(x, y, z + 3, 3.4, 3, 3, "clay" if n % 2 else "linen", 0)
        v.cyl(x, y, z + 5, z + 6, 2, "cloth", 1)
    elif s == NAVY:
        v.roll(x - 3, x + 3, y, z + 3, 2.6, 2.6, "glass", 0)
        v.box(x - 1, y + 2, z + 2, x + 1, y + 2, z + 2, "brown")
        v.front(x - 1, z + 4, ["LL.", "LLL"], v.key)
    elif s == CEDAR:
        v.cyl(x, y, z, z + 1, 1.6, "gold", 0)
        v.ball(x, y, z + 3, 2.8, 2.6, 2.4, "gold" if n % 2 else "cloth", 1)
        v.cyl(x, y, z + 5, z + 7, 1, "gold", 1)
    else:
        if n % 2:
            v.ball(x, y, z + 3, 3, 2.8, 3, "bone", 0)
            v.front(x - 2, z + 4, ["##.##", "##.##", "..#.."], v.key)
        else:
            for dx, h in ((-2, 4), (0, 7), (2, 5)):
                v.cyl(x + dx, y, z, z + h, 1.4, "accent", 0, r1=.5)


# ------------------------------------------------------------------ mesas

def table_like(v, x0, y0, x1, y1, z=12):
    legs(v, x0 + 3, y0 + 3, x1 - 3, y1 - 3, z - 1)
    if v.style in (OAK, NAVY, FROST) and x1 - x0 > 40:
        v.wood(x0 + 4, (y0 + y1) // 2 - 1, 4, x1 - 4, (y0 + y1) // 2 + 1, 6, lvl=-1)
    v.wood(x0 + 2, y0 + 2, z - 2, x1 - 2, y1 - 2, z - 1, lvl=-1)
    slab(v, x0, y0, z, x1, y1)


def little(v, x, y, z, rows, key):
    """Objeto pequeno pintado de frente, com contorno."""
    im = Image.new("RGBA", (len(rows[0]) + 2, len(rows) + 2))
    spots = [(i + 1, j + 1, ch) for j, row in enumerate(rows) for i, ch in enumerate(row) if ch != "."]
    for i, j, _ in spots:
        for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            im.putpixel((i + a, j + b), (*v.ink, 255))
    for i, j, ch in spots:
        mat, lvl = key[ch]
        im.putpixel((i, j), (*v.ramps[mat][max(0, min(10, 5 + lvl))], 255))
    v.board(x, y, z, im, 2)


def mug(v, x, y, z, mat="dark"):
    mat = "bread" if v.style == FROST else mat
    little(v, x, y, z, ["fFFf..", "mMbnn.", "mbbnmm", "mbbn.m", "mMbnmm", "nnnn.."],
           {"f": ("white", -1), "F": ("white", 2), "m": ("metal", 0), "M": ("metal", 3), "n": (mat, -2), "b": (mat, 1)})


def plate(v, x, y, z, mat, food):
    v.cyl(x, y, z, z, 4, mat, 0)
    v.ball(x, y, z + 1, 2.8, 2.4, 1.8, food, 0)


def candle(v, x, y, z, n=1):
    v.cyl(x, y, z, z, 2.4, "metal", 0)
    v.cyl(x, y, z + 1, z + 5, 1, "white", 0)
    v.board(x, y, z + 6, flame_image(0, 5, 6))


def bottle(v, x, y, z, mat):
    little(v, x, y, z, [".k.", ".c.", ".b.", "aBb", "aBb", "apb", "apb", "bbb"],
           {"k": ("bread", 1), "a": (mat, 1), "b": (mat, -1), "B": (mat, 3), "c": (mat, 2), "p": ("paper", 1)})


def table(v):
    s = v.style
    if s == CEDAR:
        # Bandeja redonda de latão sobre pés dobráveis.
        for a, b in ((8, 8), (23, 8), (8, 23), (23, 23)):
            v.cyl(a, b, 0, 10, 1.6, "wood", 0, bands={5: ("gold", 1)})
        v.cyl(15.5, 15.5, 9, 10, 10, "wood", -1)
        v.cyl(15.5, 15.5, 11, 12, 13, "gold", 0)
        for x in range(2, 30):
            for y in range(2, 30):
                r = ((x - 15.5) ** 2 + (y - 15.5) ** 2) ** .5
                if 10.6 < r < 11.8:
                    v.top_at(x, y, "gold", -2)
                elif 7 < r < 8 and (x + y) % 3:
                    v.top_at(x, y, "teal", 0)
                elif r < 10.6 and (x * y) % 7 == 0:
                    v.top_at(x, y, "gold", 2)
        teapot(v, 13, 13, 13)
        for x, y in ((21, 13), (18, 21)):
            little(v, x, y, 13, ["GgG", "CcC", "ccx", ".c."], v.key)
        return
    if s == NAVY:
        v.cyl(15.5, 15.5, 0, 11, 6, "dark", 0, bands={2: ("metal", 1), 3: ("metal", -1), 9: ("metal", 1), 10: ("metal", -1)})
        slab(v, 2, 3, 12, 29, 27)
        chart(v, 5, 6, 26, 23)
        little(v, 23, 22, 15, [".mMm.", "mLLLm", "MLrLm", "nrLLn", ".nnn."], v.key)
        return
    table_like(v, 2, 3, 29, 27)
    if s == OAK:
        runner(v, 11, 3, 20, 27, 14)
        vase(v, 15, 13, 15)
        mug(v, 24, 20, 15)
    elif s == WHEAT:
        cloth_over(v, 2, 3, 29, 27, 14)
        loaf(v, 13, 13, 16)
        mug(v, 24, 20, 16, "clay")
    else:
        mug(v, 9, 12, 15)
        candle(v, 21, 11, 15)
        plate(v, 17, 20, 15, "steel", "clay")


def runner(v, x0, y0, x1, y1, z):
    for x in range(x0, x1 + 1):
        for y in range(y0, y1 + 1):
            v.top_at(x, y, "gold" if x in (x0 + 1, x1 - 1) else "cloth", 0)
        for k in range(6):
            v.box(x, y1 + 1, z - k, x, y1 + 1, z - k, "gold" if x in (x0 + 1, x1 - 1) or k == 4 else "cloth", 0)
            v.box(x, y0 - 1, z - k, x, y0 - 1, z - k, "gold" if x in (x0 + 1, x1 - 1) or k == 4 else "cloth", 0)


def cloth_over(v, x0, y0, x1, y1, z):
    """Toalha xadrez que pende nas quatro bordas."""
    def weave(a, b):
        i, j = a // 3 % 2, b // 3 % 2
        return ("cloth", 0) if i and j else ("linen", 1) if not i and not j else ("cloth", 2)
    for x in range(x0 - 1, x1 + 2):
        for y in range(y0 - 1, y1 + 2):
            rim = x in (x0 - 1, x1 + 1) or y in (y0 - 1, y1 + 1)
            v.vox[x, y, z + 1] = (*weave(x, y), None)
            if rim:
                drop = 7 + ((x + y) % 6 < 3)
                for k in range(drop):
                    v.vox[x, y, z - k] = (*weave(x + y if x in (x0 - 1, x1 + 1) else x, z - k + 30), None)


def chart(v, x0, y0, x1, y1):
    for x in range(x0, x1 + 1):
        for y in range(y0, y1 + 1):
            land = (x - x0 - 5) ** 2 + (y - y0 - 5) ** 2 * 1.6 < 22 or (x - x1 + 5) ** 2 + (y - y1 + 4) ** 2 < 19
            v.top_at(x, y, "paper" if land else "glass", 0 if land else 1)
            if x in (x0, x1) or y in (y0, y1):
                v.top_at(x, y, "paper", 1)
            elif (x - x0) % 7 == 0 or (y - y0) % 6 == 0:
                v.top_at(x, y, "paper" if land else "glass", -2)
    for k in range(7):
        v.top_at(x0 + 6 + k * 2, y0 + 8 + k % 3, "red", 0)


def vase(v, x, y, z):
    v.cyl(x, y, z, z + 4, 1.8, "clay", 1, r1=2.8)
    im = Image.new("RGBA", (13, 11))
    d = ImageDraw.Draw(im)
    for i, (a, b) in enumerate(((2, 4), (5, 2), (8, 1), (10, 4), (6, 5), (4, 7), (9, 7))):
        d.line((6, 10, a, b), "#3f6d2f")
        d.rectangle((a - 1, b - 1, a + 1, b + 1), ("#f3e3a0", "#d8574c", "#f0f0dc")[i % 3])
        d.point((a, b), "#f0b63f")
        d.point((a - 1, b - 1), "#fffbe0")
    v.board(x, y, z + 4, im)


def loaf(v, x, y, z):
    v.wood(x - 7, y - 4, z, x + 7, y + 4, z, mat="dark", lvl=1)
    v.ball(x, y, z + 2, 6, 3.4, 3.2, "bread", 1)
    for dx in (-3, 0, 3):
        for k in range(3):
            v.top_at(x + dx + k - 1, y + 1 - k, "bread", 4)


def teapot(v, x, y, z):
    v.ball(x, y, z + 3, 4, 3.6, 3.4, "steel", 0)
    v.cyl(x, y, z + 6, z + 8, 1, "gold", 1)
    for k in range(4):
        v.box(x + 3 + k // 2, y, z + 2 + k, x + 4 + k // 2, y, z + 2 + k, "steel", 1)
    v.box(x - 6, y, z + 2, x - 6, y, z + 5, "gold", 0)


def table_long(v):
    s = v.style
    if s == CEDAR:
        for x in (5, 58):
            for y in (6, 25):
                v.cyl(x, y, 0, 9, 2, "wood", 0, bands={0: ("gold", 0), 8: ("gold", 1)})
        v.wood(4, 5, 7, 59, 26, 9, lvl=-1)
        for x in range(4, 60):
            v.front(x, 9, ["g", "A" if x % 6 < 3 else "s", "g"], v.key)
            v.front(x, 9, ["g", "A" if x % 6 < 3 else "s", "g"], v.key, "n")
        slab(v, 2, 3, 10, 61, 28)
        v.cyl(31, 15, 13, 13, 8, "gold", 0, ry=7)
        teapot(v, 30, 14, 14)
        for x, y in ((40, 12), (21, 21), (43, 20)):
            little(v, x, y, 13, ["GgG", "CcC", "ccx", ".c."], v.key)
        for i, (x, y) in enumerate(((10, 13), (13, 16), (8, 17), (12, 11), (11, 15))):
            v.ball(x, y, 15 + (i == 4) * 2, 2.2, 2.2, 2.2, ["red", "gold", "leaf", "violet", "clay"][i], 1)
        for x in range(48, 58):
            for y in range(9, 22):
                v.top_at(x, y, "second" if (x + y) % 4 else "gold", 0)
        return
    table_like(v, 2, 4, 61, 27)
    if s == OAK:
        for x in range(2, 62):
            for y in range(12, 20):
                v.top_at(x, y, "gold" if y in (13, 18) else "cloth", 0)
        v.top(8, 12, MOTIFS["leaf"], v.key)
        v.top(48, 12, MOTIFS["leaf"], v.key)
        candle(v, 31, 14, 15)
        loaf(v, 19, 9, 15)
        mug(v, 43, 8, 15)
        plate(v, 14, 23, 15, "linen", "clay")
        plate(v, 41, 23, 15, "linen", "leaf")
        mug(v, 26, 23, 15)
    elif s == WHEAT:
        cloth_over(v, 14, 4, 49, 27, 14)
        vase(v, 31, 12, 16)
        loaf(v, 22, 20, 16)
        plate(v, 41, 20, 16, "clay", "red")
        mug(v, 8, 12, 15, "clay")
        bottle(v, 55, 11, 15, "leaf")
    elif s == NAVY:
        chart(v, 13, 7, 40, 24)
        v.roll(44, 57, 10, 17, 2, 2, "metal", 0)
        v.roll(44, 48, 10, 17, 2.8, 2.8, "brown", 0)
        plate(v, 50, 21, 15, "linen", "steel")
        mug(v, 7, 12, 15)
        candle(v, 8, 21, 15)
    else:
        for x in range(20, 44):
            for y in range(4, 28):
                e = min(x - 20, 43 - x)
                if e + noise(x, y // 2) % 3 > 1:
                    v.vox[x, y, 15] = ("fur", -1 if noise(x, y // 3) < 70 else 0, None)
        candle(v, 32, 11, 16)
        v.cyl(12, 16, 15, 15, 7, "wood", 1, ry=6)
        v.ball(12, 15, 18, 5, 4, 3.4, "clay", 0)
        v.box(17, 15, 17, 20, 16, 18, "bone", 1)
        for x, y in ((25, 23), (47, 9), (53, 21)):
            mug(v, x, y, 15)
        plate(v, 41, 21, 16, "steel", "bread")


# --------------------------------------------------------------- assentos

def chair(v):
    s = v.style
    if s == CEDAR:
        # Assento baixo com almofadões.
        v.wood(6, 7, 0, 25, 25, 3, plank=0)
        for x in range(6, 26):
            v.front(x, 3, ["g", "a" if x % 4 < 2 else "v", "v", "g"], v.key)
        for x in range(6, 26):
            h = 15 + round(5 * (1 - abs(x - 15.5) / 10) ** 1.3)
            v.wood(x, 6, 4, x, 8, h, grain="z")
            v.box(x, 6, h, x, 8, h + 1, "gold", 1)
        v.ball(15.5, 17, 6, 9.5, 8, 3.4, "cloth", 1)
        v.ball(15.5, 11, 11, 7, 3, 6, "second", 0)
        v.ball(15.5, 13, 11, 1.4, 2, 1.4, "gold", 2)
        return
    x0, x1, y0, y1, seat = 7, 24, 8, 25, 9
    back = {OAK: 25, WHEAT: 23, NAVY: 22, FROST: 23}[s]
    for x in (x0 + 1, x1 - 1):
        if s == FROST:
            v.cyl(x, y1 - 2, 0, seat, 2.4, "wood", 0)
            v.cyl(x, y0 + 1, 0, back, 2.6, "wood", 0, cap="fur")
        elif s == WHEAT:
            for z in range(back + 1):
                r = 2.1 - .7 * (z % 6 in (2, 3))
                v.cyl(x, y0 + 1, z, z, r, "wood", 0)
                if z < seat:
                    v.cyl(x, y1 - 1, z, z, r, "wood", 0)
            v.ball(x, y0 + 1, back + 1, 2.4, 2.4, 2.2, "wood", 1)
        else:
            m = "dark" if s == NAVY else "wood"
            v.wood(x - 1, y1 - 3, 0, x + 1, y1 - 1, seat, grain="z", mat=m)
            v.wood(x - 1, y0, 0, x + 1, y0 + 2, back, grain="z", mat=m)
    v.wood(x0, y0, seat, x1, y1, seat + 1, grain="x", plank=5, lvl=1, mat="dark" if s == NAVY else "wood")
    if s == OAK:
        for x in range(x0 + 3, x1 - 2):
            t = abs(x - 15.5) / 8
            v.wood(x, y0, 13, x, y0 + 1, back - 1 + round(4 * (1 - t * t)), grain="z")
            v.box(x, y0, back + round(4 * (1 - t * t)), x, y0 + 2, back + round(4 * (1 - t * t)), "wood", 2)
        v.mark(12, back + 1, "leaf")
        v.box(x0 + 2, y0 + 4, seat + 2, x1 - 2, y1 - 1, seat + 3, "cloth", 0)
        for x in range(x0 + 3, x1 - 2):
            v.top_at(x, y1 - 2, "gold", 0)
            v.top_at(x, y0 + 5, "gold", 0)
    elif s == WHEAT:
        for z in (14, 18, 22):
            v.wood(x0 + 2, y0, z, x1 - 2, y0 + 2, z + 1, lvl=1)
        # Palhinha trançada.
        for x in range(x0 + 1, x1):
            for y in range(y0 + 3, y1):
                v.top_at(x, y, "accent", (0 if (x + y) % 4 < 2 else -2) if abs(x - 15.5) > abs(y - 17) else (1 if (x - y) % 4 < 2 else -1))
        v.front(12, 23, ["..A.A..", ".aAaAa.", "..bbb.."], v.key)
    elif s == NAVY:
        for z in range(13, back + 1):
            for x in range(x0 + 3, x1 - 2):
                if (x + z) % 4 == 0 or (x - z) % 4 == 0:
                    v.vox[x, y0 + 1, z] = ("rope", 0, None)
        v.wood(x0 - 1, y0, back, x1 + 1, y0 + 2, back + 2, lvl=1)
        v.box(x0 + 2, y0 + 4, seat + 2, x1 - 2, y1 - 1, seat + 3, "cloth", 0)
        for x in range(x0 + 2, x1 - 1, 4):
            for y in range(y0 + 4, y1):
                v.top_at(x, y, "linen", 0)
                v.top_at(x + 1, y, "linen", 0)
    else:
        for z in (14, 19):
            v.roll(x0, x1, y0 + 1, z + 1, 1.8, 2, "wood", 0, grain=True)
        pelt(v, x0 + 1, y0 + 2, x1 - 1, y1 + 1, seat + 2)
        for x in range(x0 + 3, x1 - 2):
            for z in range(seat + 3, back - noise(x, 2) % 3 + 1):
                v.vox[x, y0 + 3, z] = ("fur", -1 if noise(x, z // 3) < 80 else 1, None)


def pelt(v, x0, y0, x1, y1, z, mat="fur"):
    for x in range(x0, x1 + 1):
        for y in range(y0, y1 + 1):
            n = noise(x, y // 3, 6)
            v.vox[x, y, z] = (mat, -2 if n < 50 else 1 if n > 200 else 0, None)
        for k in range(1, 3 + noise(x, 7) % 4):
            v.vox[x, y1, z - k] = (mat, -1 if x % 3 else 1, None)


def stool(v):
    s = v.style
    if s == CEDAR:
        # Pufe de couro com costuras douradas.
        v.ball(15.5, 16, 5, 10.5, 9.5, 6, "cloth", 0)
        v.cyl(15.5, 16, 0, 2, 9, "gold", -1)
        for x in range(5, 27):
            for y in range(6, 27):
                dx, dy = x - 15.5, y - 16
                if abs(dx) < .8 or abs(dy) < .8 or abs(abs(dx) - abs(dy)) < .8:
                    v.top_at(x, y, "gold", 1)
                if dx * dx + dy * dy < 9:
                    v.top_at(x, y, "second", 1)
        return
    if s == NAVY:
        v.cyl(15.5, 16, 0, 9, 7, "dark", 0, bands={1: ("metal", 0), 2: ("metal", 1), 7: ("metal", 0), 8: ("metal", 1)})
        v.cyl(15.5, 16, 10, 11, 8, "wood", 1)
        for r in (6.5, 4, 1.5):
            for x in range(7, 25):
                for y in range(7, 26):
                    if abs(((x - 15.5) ** 2 + (y - 16) ** 2) ** .5 - r) < .8:
                        v.top_at(x, y, "rope", 0 if (x + y) % 3 else -2)
        return
    for a, b in ((10, 11), (21, 11), (10, 22), (21, 22)):
        v.cyl(a, b, 0, 8, 1.7, "wood", -1)
    if s == OAK:
        v.cyl(15.5, 16, 9, 11, 8.6, "wood", 0)
        v.cyl(15.5, 16, 12, 13, 7.4, "cloth", 0)
        v.top(12, 12, MOTIFS["leaf"], v.key)
    elif s == WHEAT:
        v.cyl(15.5, 16, 9, 11, 8.2, "wood", 1)
        for x in range(6, 26):
            for y in range(6, 26):
                r = ((x - 15.5) ** 2 + (y - 16) ** 2) ** .5
                if r < 7:
                    v.top_at(x, y, "accent", 0 if int(r) % 2 else -2)
                if r < 2:
                    v.top_at(x, y, "cloth", 1)
    else:
        v.cyl(15.5, 16, 0, 9, 7, "wood", 0)
        v.cyl(15.5, 16, 3, 4, 7.6, "iron", 0)
        v.cyl(15.5, 16, 10, 11, 8.4, "white", 0)
        for x in range(6, 26):
            for y in range(6, 28):
                if noise(x, y // 2) < 60:
                    v.top_at(x, y, "white", -2)
        for x in range(8, 24):
            for k in range(noise(x, 3) % 4 + 1):
                v.front_at(x, 9 - k, "white", -1)


def bench(v):
    s = v.style
    x0, x1, y0, y1, seat = 3, 60, 10, 23, 8
    if s == CEDAR:
        v.wood(x0, y0 - 1, 0, x1, y1 + 1, 4)
        for x in range(x0, x1 + 1):
            for face in "sn":
                v.front(x, 4, ["g", "A" if x % 6 < 3 else "s", "a" if x % 6 < 3 else "t", "g"], v.key, face)
        v.box(x0 + 1, y0, 5, x1 - 1, y1, 7, "cloth", 0)
        for x in range(x0 + 1, x1, 5):
            for y in range(y0, y1 + 1):
                v.top_at(x, y, "gold", 0)
        for x, m in ((9, "second"), (54, "gold")):
            v.ball(x, 16, 10, 4.5, 6.5, 4, m, 0)
        return
    for x in (x0 + 5, x1 - 5):
        if s == FROST:
            for y in (y0 + 3, y1 - 3):
                v.cyl(x, y, 0, seat - 1, 3, "wood", 0)
        elif s == WHEAT:
            for y in (y0 + 2, y1 - 2):
                v.cyl(x, y, 0, seat - 1, 2, "wood", 0)
        else:
            v.wood(x - 2, y0 + 1, 0, x + 2, y1 - 1, seat - 1, grain="z", mat="dark" if s == NAVY else "wood", lvl=-1)
    v.wood(x0 + 6, 15, 3, x1 - 6, 17, 5, lvl=-1)
    slab(v, x0, y0, seat, x1, y1)
    if s == OAK:
        for x in range(12, 52):
            for y in range(y0, y1 + 1):
                v.top_at(x, y, "gold" if y in (y0 + 1, y1 - 1) or x in (13, 50) else "cloth", 0)
        for x in (16, 29, 42):
            v.top(x, y0 + 3, MOTIFS["leaf"], v.key)
    elif s == WHEAT:
        for c in (17, 46):
            v.box(c - 8, y0 + 1, seat + 3, c + 8, y1 - 1, seat + 4, "cloth", 0)
            for x in range(c - 8, c + 9):
                for y in range(y0 + 1, y1):
                    if (x - c) % 4 == 0 or (y - y0) % 4 == 0:
                        v.top_at(x, y, "linen", 0)
    elif s == NAVY:
        for x in (15, 16, 17, 46, 47, 48):
            v.box(x, y0 - 1, seat - 1, x, y1 + 1, seat + 3, "rope", 0 if x % 2 else -2)
    else:
        pelt(v, 14, y0 - 1, 49, y1 + 1, seat + 3)


# -------------------------------------------------------------- expositores

def weapon_rack(v):
    s = v.style
    x0, x1, y = 4, 59, 14
    m = "dark" if s == NAVY else "wood"
    v.wood(x0 - 1, y - 4, 0, x1 + 1, y + 6, 3, mat=m, lvl=-1)
    for x in (x0 + 1, 31, x1 - 1):
        if s == FROST:
            v.cyl(x, y, 4, 31, 2.8, "wood", 0, cap="fur")
            v.cyl(x, y, 8, 9, 3.3, "iron", 1)
            v.cyl(x, y, 25, 26, 3.3, "iron", 1)
        elif s == NAVY:
            v.cyl(x, y, 4, 30, 2.4, "wood", 0)
            for z in list(range(7, 11)) + list(range(23, 27)):
                v.cyl(x, y, z, z, 3, "rope", 0 if z % 2 else -2)
            v.cyl(x, y, 31, 32, 2.6, "metal", 1)
        elif s == CEDAR:
            v.cyl(x, y, 4, 30, 2, "wood", 0, bands={5: ("gold", 1), 16: ("gold", 1), 29: ("gold", 1)})
            v.ball(x, y, 32, 2.6, 2.6, 2.4, "gold", 0)
        elif s == WHEAT:
            for z in range(4, 31):
                v.cyl(x, y, z, z, 2.4 - .8 * (z % 7 in (2, 3, 4)), "wood", 0)
            v.ball(x, y, 32, 2.6, 2.6, 2.4, "wood", 1)
        else:
            v.wood(x - 2, y - 2, 4, x + 2, y + 2, 30, grain="z")
            v.ball(x, y, 32, 2.4, 2.4, 2.8, "leaf", 1)
    # Fundo forrado atrás das armas e travessas com ganchos.
    for a, b in ((x0 + 4, 28), (34, x1 - 4)):
        for x in range(a, b + 1):
            hang = 6 if s in (OAK, WHEAT, CEDAR) and abs(x - (a + b) / 2) > 8 else 5
            for z in range(hang, 28):
                if s == NAVY:
                    if (x + z) % 5 == 0 or (x - z) % 5 == 0:
                        v.vox[x, y - 1, z] = ("rope", -1, None)
                elif s == FROST:
                    n = noise(x, z // 3)
                    if z > hang + n % 4 and min(x - a, b - x) >= n % 2:
                        v.vox[x, y - 1, z] = ("fur", -2 if n < 80 else 0, None)
                else:
                    e = min(x - a, b - x, z - hang)
                    v.vox[x, y - 1, z] = ("gold", -1, None) if e == 1 else ("cloth", -1 if (x + z) % 6 else -2, None)
    for z in (9, 26):
        v.wood(x0, y - 1, z, x1, y + 1, z + 2, mat=m, lvl=1)
    for c in (18, 46):
        for dx in (-7, 7):
            v.box(c + dx, y + 2, 26, c + dx, y + 4, 27, "metal", 1)
            v.box(c + dx, y + 4, 28, c + dx, y + 4, 29, "metal", 2)
    if s == OAK:
        v.wood(20, y - 2, 28, 43, y, 34, lvl=0)
        v.mark(28, 35, "leaf")
    elif s == WHEAT:
        v.wood(26, y - 1, 28, 36, y, 38, grain="z")
        v.mark(28, 38, "wheat")
    elif s == NAVY:
        v.cyl(31, y, 33, 34, 1.2, "metal", 0)
        v.mark(28, 26, "anchor")
    elif s == CEDAR:
        for x in range(8, 56):
            t = (abs((x - 8) % 24 - 12) / 12)
            v.box(x, y, 29, x, y + 1, 30 + round(4 * (1 - t)), "wood", 1)
            v.box(x, y, 31 + round(4 * (1 - t)), x, y + 1, 31 + round(4 * (1 - t)), "gold", 1)
    else:
        antlers(v, 31, y, 31)
    v.point("slot0", 18, y + 4, 17)
    v.point("slot1", 46, y + 4, 17)


def armor_stand(v):
    s = v.style
    c, y = 16, 15
    if s in (OAK, WHEAT, FROST):
        v.wood(c - 9, y - 2, 0, c + 9, y + 2, 2, mat="dark" if s == OAK else "wood")
        v.wood(c - 2, y - 9, 0, c + 2, y + 9, 2, mat="dark" if s == OAK else "wood", grain="y")
    else:
        v.cyl(c, y, 0, 2, 9, "dark" if s == NAVY else "wood", 0, bands={1: ("metal", 1)})
    v.cyl(c, y, 3, 14, 1.9, "wood", 0)
    # Manequim: tronco forrado, ombros e cabeça.
    body = {OAK: "cloth", WHEAT: "linen", NAVY: "rope", CEDAR: "cloth", FROST: "fur"}[s]
    v.cyl(c, y, 12, 19, 6.4, body, -1, r1=5.6, ry=4)
    v.cyl(c, y, 20, 26, 5.6, body, -1, r1=8, ry=4)
    v.ball(c, y, 27, 9, 4.4, 2.6, body, 0)
    for z in range(14, 27, 3):
        v.front_at(c, z, "metal", 1)
    if s == NAVY:
        for z in range(14, 28, 2):
            for x in range(6, 27):
                v.front_at(x, z, "rope", -3)
    if s == CEDAR:
        for x in range(8, 25):
            v.front_at(x, 15, "gold", 0)
    v.cyl(c, y, 29, 31, 1.8, "wood", 0)
    v.ball(c, y, 34, 4, 4, 4, "wood" if s != FROST else "bone", 1)
    if s == OAK:
        v.mark(13, 26, "leaf")
    elif s == WHEAT:
        v.mark(13, 26, "wheat")
    elif s == CEDAR:
        v.mark(13, 26, "tile")
    elif s == FROST:
        antlers(v, c, y, 37)
    v.point("slot0", c, y + 4, 36)
    v.point("slot1", c, y + 5, 21)
    v.point("slot2", c + 9, y + 9, 10)


def showcase(v):
    s = v.style
    a, b = 5, 26
    if s == OAK:
        v.wood(a, 7, 0, b, 26, 2, mat="dark")
        v.wood(a + 2, 9, 3, b - 2, 24, 11, grain="z", plank=6)
        v.mark(12, 11, "leaf")
        slab(v, a, 7, 12, b, 26)
    elif s == WHEAT:
        legs(v, a + 2, 9, b - 2, 24, 11)
        v.wood(a + 1, 8, 5, b - 1, 25, 11, plank=7)
        v.front(14, 9, ["mMm", "mmm"], v.key)
        slab(v, a, 7, 12, b, 26)
    elif s == NAVY:
        # Cabrestante com tampo de latão.
        v.cyl(15.5, 16, 0, 2, 11, "dark", 0, cap="dark")
        v.cyl(15.5, 16, 3, 11, 7, "wood", 0, r1=6)
        for z in range(4, 10):
            v.cyl(15.5, 16, z, z, 8, "rope", 0 if z % 2 else -2)
        v.cyl(15.5, 16, 12, 14, 11, "dark", 1, bands={13: ("metal", 1)})
    elif s == CEDAR:
        v.box(a + 1, 8, 0, b - 1, 25, 1, "gold", -1)
        v.wood(a + 2, 9, 2, b - 2, 24, 11, mat="stone")
        for x in range(a + 2, b - 1):
            for z in range(3, 11):
                p = abs((x - a) % 7 - 3) + abs(z - 7)
                v.front_at(x, z, "accent" if p == 3 else "gold" if p < 2 else "teal", 0)
        slab(v, a, 7, 12, b, 26)
    else:
        v.box(a, 7, 0, b, 26, 3, "stone", -1)
        v.box(a + 2, 9, 4, b - 2, 24, 11, "stone", 0)
        for z in range(4, 12):
            for x in range(a + 2, b - 1):
                if z in (4, 8) or (x + (z > 8) * 4) % 8 == 0:
                    v.front_at(x, z, "stone", -2)
        v.mark(12, 12, "flake")
        v.box(a, 7, 12, b, 26, 14, "stone", 1)
        for x in (a + 1, b - 1):
            for y in (8, 25):
                v.cyl(x, y, 0, 17 + (y == 8) * 3, 1.8, "accent", 0, r1=.5)
    cushion = "second" if s in (CEDAR, FROST) else "cloth"
    v.box(8, 10, 15, 23, 23, 16, cushion, 0)
    v.box(9, 11, 17, 22, 22, 17, cushion, 1)
    for x in (8, 23):
        for y in (10, 23):
            v.ball(x, y, 16, 1.4, 1.4, 1.4, "gold", 1)
    for x in range(12, 20):
        for y in range(14, 20):
            if (x - 15.5) ** 2 / 14 + (y - 16.5) ** 2 / 8 <= 1:
                v.top_at(x, y, cushion, -2)
    v.point("slot0", 15.5, 18, 26)


# ------------------------------------------------------------------- fogo

def flame_image(frame, w, h, cold=False):
    """Língua de fogo em quatro quadros que se repetem."""
    im = Image.new("RGBA", (w, h))
    data = im.load()
    c = (w - 1) / 2
    tones = [(0, "ea5a1e"), (.36, "ffa52e"), (.66, "ffe07a"), (.88, "fffce0")]
    if cold:
        tones = [(0, "2f7fc4"), (.36, "63c4ec"), (.66, "bff3ff"), (.88, "ffffff")]
    for y in range(h):
        t = 1 - y / max(1, h - 1)
        sway = (t ** 1.5) * [0, 1.2, 0, -1.2][frame] * w / 8
        half = (w / 2) * (1 - t) ** .62 * (.62 + .38 * min(1, (1 - t) * 0 + t * 3 + .25))
        half *= 1 + .1 * [0, 1, -1, .5][(frame + y) % 4]
        for x in range(w):
            r = abs(x - c - sway) / max(.6, half)
            if r <= 1 and (t < .8 or frame != 2):
                heat = (1 - r) * .75 + (1 - t) * .35
                col = [c for lim, c in tones if heat >= lim][-1]
                data[x, y] = (*rgb(col), 255)
    return im


def fireplace(v, frame):
    s = v.style
    x0, x1, y0, y1, top = 3, 60, 8, 25, 27
    wall = {OAK: "stone", WHEAT: "brick", NAVY: "stone", CEDAR: "bread", FROST: "stone"}[s]
    v.box(x0 - 1, y0, 0, x1 + 1, y1 + 3, 1, "stone", -1)
    v.box(x0, y0, 2, x1, y1, top, wall, 0)
    masonry(v, x0, x1, 2, top, wall, s)
    c = 31.5
    arched = s in (OAK, WHEAT, CEDAR)
    for x in range(17, 47):
        h = 17 + round((8 if s == CEDAR else 5) * max(0, 1 - (abs(x - c) / 15) ** 2) ** .5) if arched else 20
        v.cut(x, y0 + 7, 2, x, y1, h)
        for y in range(y0 + 7, y1 + 1):
            v.vox[x, y, 1] = ("soot", -1, None)
        for z in range(2, h + 1):
            v.vox[x, y0 + 6, z] = ("fire", -5 + max(0, (11 - z) // 3) + (abs(x - c) < 9), None) if z < 11 else ("soot", -3, None)
        for k in range(1, 4):
            m, l = (wall, 1 if (x + k) % 4 else -2) if s != CEDAR else (("gold", 1) if k == 1 else ("accent", 0 if x % 4 < 2 else 2))
            if h + k < top:
                v.front_at(x, h + k, m, l)
    if s == CEDAR:
        for x in list(range(12, 17)) + list(range(47, 52)):
            for z in range(3, 22):
                v.front_at(x, z, "accent" if (x + z) % 4 < 2 else "teal", 0)
    # Consolo.
    if s == CEDAR:
        v.box(x0 - 1, y0, top, x1 + 1, y1 + 2, top + 1, "gold", 0)
        for k in range(12):
            v.box(14 + k // 2, y0, top + 2 + k, 49 - k // 2, y1 - 7 - k // 3, top + 2 + k, "bread", 1)
        for x in range(20, 44):
            v.front_at(x, top + 5, "accent" if x % 4 < 2 else "gold", 0)
    else:
        v.wood(x0 - 2, y0, top, x1 + 2, y1 + 3, top + 2, lvl=1, mat="wood" if s != NAVY else "dark")
        v.box(16, y0, top + 3, 47, y1 - 10, top + 17, wall, 0)
        masonry(v, 16, 47, top + 3, top + 17, wall, s)
        v.box(15, y0, top + 17, 48, y1 - 9, top + 18, wall, 1)
        for x in range(19, 45):
            for y in range(y0 + 2, y1 - 11):
                v.top_at(x, y, "soot", -2 if y < y0 + 4 else 0)
    if s == OAK:
        for x in range(x0 - 1, x1 + 1, 2):
            v.front_at(x, top + 1, "wood", -3)
        ivy(v, 5, y1 + 3, top + 2)
        ivy(v, 54, y1 + 3, top + 2)
        v.mark(28, top + 14, "leaf")
        candle(v, 53, 19, top + 3)
    elif s == WHEAT:
        v.mark(28, top + 15, "wheat")
        for x in (8, 55):
            v.ball(x, 18, top + 6, 3.6, 3.4, 3.4, "clay", 1)
            v.cyl(x, 18, top + 9, top + 10, 2, "linen", 0)
        for x in range(x0, x1 + 1):
            v.front_at(x, top, "cloth", 1 if x % 6 < 3 else -2)
    elif s == NAVY:
        v.mark(28, top + 14, "anchor")
        v.roll(6, 13, 18, top + 6, 2.6, 2.6, "glass", 1)
        v.wood(5, 16, top + 3, 14, 20, top + 3, mat="dark")
        v.cyl(54, 18, top + 3, top + 7, 2.4, "metal", 0, cap="white")
        for x in range(x0, x1 + 1):
            v.front_at(x, top + 1, "rope", 0 if x % 3 else -3)
    elif s == FROST:
        antlers(v, 32, y1 - 8, top + 7)
        for x in range(13, 51):
            v.front_at(x, 21, "iron", 1)
            v.front_at(x, 22, "iron", -1)
        for x in range(x0, x1 + 1):
            for k in range(noise(x // 2, 5) % 4):
                v.front_at(x, top + 2 - k, "snow", 0)
    # Lenha, brasas e chama.
    for x, y in ((21, 19), (24, 23)):
        v.roll(x, 63 - x, y, 4, 2.2, 2.2, "brown", 0)
        for e in (x, 63 - x):
            v.roll(e, e, y, 4, 2.2, 2.2, "bread", 0)
    for x in range(20, 44):
        if noise(x, frame) < 130:
            v.vox[x, 25, 2] = ("fire", noise(x, frame, 2) % 3, None)
    for dx, w, h in ((-9, 9, 11), (8, 9, 12), (0, 13, 17)):
        v.board(31 + dx, 24, 4, flame_image((frame + (dx % 4)) % 4, w, h), 9, "s")
    # De lado, uma chama só, dentro do vão.
    v.board(33, 17, 3, flame_image(frame, 9, 15), 2, "e")
    v.point("light", 31.5, 20, 10)


def masonry(v, x0, x1, z0, z1, mat, s):
    if s == CEDAR:
        for x in range(x0, x1 + 1):
            for z in range(z0, z1 + 1):
                if noise(x // 3, z // 2, 3) < 40:
                    v.front_at(x, z, mat, -1)
        return
    hgt = 4 if s == WHEAT else 6
    wid = 8 if s == WHEAT else 12
    for z in range(z0, z1 + 1):
        for x in range(x0, x1 + 1):
            row = (z - z0) // hgt
            u = (x - x0 + (row % 2) * wid // 2)
            l = noise(row, u // wid, 21) % 3 - 1
            if (z - z0) % hgt == 0 or u % wid == 0:
                l = -3
            elif (z - z0) % hgt == hgt - 1:
                l += 1
            v.front_at(x, z, mat, l)
            v.front_at(x, z, mat, l, "n")
    for y in range(4, 26):
        for z in range(z0, z1 + 1):
            if (z - z0) % hgt == 0 or (y + (z - z0) // hgt % 2 * 5) % 10 == 0:
                v.side(y, z, ["q"], {"q": (mat, -3)})


def ivy(v, x, y, z):
    for i in range(11):
        k = noise(x, i)
        v.box(x + k % 5, y, z - i, x + 1 + k % 5, y + 1, z - i, "leaf" if k % 3 else "fern", k % 3)


def lamp(v, frame):
    s = v.style
    c, y = 16, 17
    if s == OAK:
        # Galho entalhado com lanterna de folhas.
        v.cyl(c, y, 0, 2, 6.4, "dark", 1)
        v.cyl(c, y, 3, 22, 1.8, "wood", 0)
        for z in range(5, 21):
            a = z % 8
            v.front_at(c - 1 + a // 3, z, "leaf" if a < 6 else "fern", 1)
        z0, r, glass = 22, 5, "gold"
        v.cyl(c, y, z0, z0 + 1, 6, "metal", 0)
        v.cyl(c, y, z0 + 10, z0 + 11, 6.6, "metal", 0)
        v.cyl(c, y, z0 + 12, z0 + 15, 5, "wood", 1, r1=1.6)
        for side in (-1, 1):
            v.ball(c + side * 5, y + 2, z0 + 12, 2.6, 2, 1.8, "leaf", 1)
        v.ball(c, y, z0 + 16, 1.6, 1.6, 1.8, "accent", 0)
    elif s == WHEAT:
        v.cyl(c, y, 0, 1, 6.5, "iron", 0)
        v.cyl(c, y, 2, 25, 1.5, "wood", 0, bands={z: ("iron", 0) for z in (6, 14, 22)})
        for side in (-1, 0, 1):
            for i in range(8 if side else 1):
                v.box(c + side * i, y, 23 + i * i // 14, c + side * i, y, 24 + i * i // 14, "iron", 1)
            x = c + side * 7
            z = 27 + (side == 0) * 2
            v.cyl(x, y, z - 1, z, 2.4, "metal", 1)
            v.cyl(x, y, z + 1, z + 5, 1.1, "white", 0)
            v.board(x, y + 1, z + 6, flame_image((frame + side) % 4, 5, 7))
        v.front(13, 14, ["rRRRr", ".rrr.", ".r.r."], v.key)
        v.point("light", c, y, 34)
        return
    elif s == NAVY:
        v.cyl(c, y, 0, 3, 6, "dark", 0, bands={1: ("metal", 0)})
        v.cyl(c, y, 4, 22, 1.8, "wood", 0)
        for z in list(range(5, 11)):
            v.cyl(c, y, z, z, 2.7, "rope", 0 if z % 2 else -2)
        z0, r, glass = 22, 5, "glass"
        v.cyl(c, y, z0, z0 + 1, 6.2, "metal", 0)
        v.cyl(c, y, z0 + 10, z0 + 11, 6.2, "metal", 0)
        v.cyl(c, y, z0 + 12, z0 + 14, 4.6, "wood", 0, r1=2.4)
        v.cyl(c, y, z0 + 14, z0 + 15, 1, "metal", 2)
    elif s == CEDAR:
        v.cyl(c, y, 0, 2, 6, "gold", -1)
        v.cyl(c, y, 3, 20, 1.3, "gold", 0, bands={8: ("teal", 0), 9: ("teal", 1), 15: ("teal", 0)})
        z0, r, glass = 21, 5, "gold"
        v.cyl(c, y, z0, z0 + 1, 6, "gold", 0)
        v.ball(c, y, z0 + 11, 6.4, 6.4, 5, "teal", 0, half=True)
        v.cyl(c, y, z0 + 15, z0 + 18, 1, "gold", 2)
    else:
        # Braseiro de ferro com chifres e chama de cristal.
        for a, b in ((9, 13), (23, 13), (16, 24)):
            for i in range(17):
                t = i / 16
                x, yy = round(a + (c - a) * t), round(b + (y - b) * t)
                v.box(x, yy, i, x + 1, yy + 1, i + 1, "iron", 0)
        v.cyl(c, y, 16, 21, 4, "iron", -1, r1=7, cap="soot")
        for x in (c - 7, c + 7):
            for i in range(6):
                k = 1 if x > c else -1
                v.box(x + k * (i // 2), y, 20 + i, x + k * (i // 2), y, 21 + i, "bone", 1)
        for dx in (-3, 3, 0):
            v.cyl(c + dx, y + (dx == 0) * 2, 21, 24, 1.8, "accent", 0, r1=.6)
        v.board(c, y + 2, 21, flame_image(frame, 11, 16, True), 4)
        v.point("light", c, y, 28)
        return
    for z in range(z0 + 2, z0 + 10):
        v.cyl(c, y, z, z, r, "fire", 1 + (z < z0 + 6) + [0, 1, 0, -1][(frame + z) % 4])
    for a in (-1, 1):
        for b in (-1, 1):
            v.box(round(c + a * r * .8), round(y + b * r * .8), z0 + 2, round(c + a * r * .8), round(y + b * r * .8), z0 + 9, "metal" if s != CEDAR else "gold", -1)
    v.board(c, y + 3, z0 + 2, flame_image(frame, 5, 8), 4)
    if s == CEDAR:
        for z in range(z0 + 2, z0 + 10):
            for x in range(c - 5, c + 6):
                if (x + z) % 4 == 0 and abs(x - c) > 2:
                    v.front_at(x, z, "gold", -1)
    v.point("light", c, y, z0 + 6)


# --------------------------------------------------------------- plantas

def leaves(style, frame=0):
    im = Image.new("RGBA", (40, 40))
    d = ImageDraw.Draw(im)
    if style == OAK:
        # Samambaia farta.
        for k, (x, y) in enumerate(((3, 22), (36, 21), (6, 11), (33, 10), (13, 4), (26, 3), (20, 8), (9, 27), (31, 27), (20, 20))):
            for t in range(13):
                a = 20 + (x - 20) * t / 12
                b = 37 + (y - 37) * t / 12 - 6 * (t / 12) * (1 - t / 12) * 2
                r = 3 - abs(t - 5) * .32
                col = ["#2f5a2c", "#4f8a34", "#79ad3e", "#a9cf5c"][min(3, (k + t // 4) % 3 + (t > 9))]
                d.line((a - r, b + 1, a, b), "#2a4a2a")
                d.line((a, b, a + r, b + 1), "#38682f")
                d.line((a - r, b, a - 1, b - 1), col)
                d.line((a + 1, b - 1, a + r, b), col)
                d.point((a, b), "#d5ea83" if t % 3 == 0 else "#4f7a34")
    elif style == WHEAT:
        # Girassóis e espigas.
        for x, y in ((4, 9), (36, 8), (12, 4), (30, 3)):
            d.line((20 + (x - 20) // 3, 38, x, y + 5), "#c08a2e")
            for t in range(9):
                d.line((x - 2 + t % 2 * 2, y + t, x + t % 2 * 2, y + t), "#f2c545" if t % 2 else "#d89a30")
            d.point((x, y - 1), "#fff0a8")
        for x, y, r in ((10, 19, 7), (29, 17, 7), (20, 9, 8)):
            d.line((20, 39, x, y), "#3a6a2c", 2)
            d.line((20, 39, x, y), "#6d9c3a")
            d.polygon([(20, 34), (x + 4, y + 13), (x + 9, y + 12), (x + 6, y + 17)], "#4a7d30")
            for a, b in ((0, -r), (5, -5), (r, 0), (5, 5), (0, r), (-5, 5), (-r, 0), (-5, -5), (3, -r + 1), (-3, -r + 1), (3, r - 1), (-3, r - 1)):
                d.line((x, y, x + a, y + b), "#c97a1c", 3)
                d.line((x, y, x + a, y + b), "#ffd23f")
            d.ellipse((x - 3, y - 3, x + 3, y + 3), "#6b3a22", "#3f2018")
            d.point([(x - 1, y - 2), (x + 1, y), (x - 2, y)], "#a8683a")
    elif style == NAVY:
        # Hortênsias azuis.
        for x, y in ((5, 26), (35, 26), (20, 30), (3, 18), (37, 17), (12, 32), (28, 32)):
            d.polygon([(20, 34), (x - 3, y + 1), (x, y - 4), (x + 4, y + 1)], "#2f6b46", "#1f4a38")
            d.line((20, 33, x, y - 2), "#6fae62")
        for k, (x, y, r) in enumerate(((10, 18, 7), (29, 17, 8), (19, 9, 8), (20, 24, 7))):
            for a in range(-r, r + 1):
                for b in range(-r, r + 1):
                    q = (a * a + b * b) / (r * r)
                    if q <= 1:
                        n = noise((x + a) // 2, (y + b) // 2, k)
                        l = 2 - q * 1.6 - (a + b) / r * 1.1 + (n % 3 - 1) * .7
                        im.putpixel((x + a, y + b), (*rgb(["2b4a94", "3f6fc0", "6c9fe4", "a9cdf6", "e4f3ff"][max(0, min(4, round(l)))]), 255))
    elif style == CEDAR:
        # Palmeira de folhas arqueadas.
        d.line((20, 39, 21, 16), "#5b3426", 4)
        d.line((19, 39, 20, 16), "#a9683a", 2)
        for y in range(18, 39, 3):
            d.line((18, y, 22, y), "#6b3d28")
        for k, (x, y) in enumerate(((1, 25), (39, 24), (3, 13), (37, 12), (10, 3), (31, 2), (12, 28), (30, 28))):
            for t in range(15):
                u = t / 14
                a = 20 + (x - 20) * u
                b = 15 + (y - 15) * u * u - 5 * u * (1 - u) * 2
                n = 1 + 5 * u * (1.15 - u) * 1.4
                d.line((a, b, a - 1, b + n), ["#1c5a4c", "#2b7a55"][t % 2])
                d.line((a, b, a + 1, b + n - 1), ["#3f9a5a", "#2b7a55"][t % 2])
                d.point((a, b), "#a8dc72")
        for a, b in ((17, 17), (22, 18), (20, 20)):
            d.ellipse((a - 2, b - 2, a + 1, b + 1), "#d8792c", "#8a3f20")
            d.point((a - 1, b - 1), "#ffc868")
    else:
        # Pinheiro anão nevado.
        d.line((20, 39, 20, 30), "#4a322c", 4)
        for j, (y, r) in enumerate(((35, 14), (27, 12), (19, 9), (11, 6))):
            for a in range(-r, r + 1):
                h = round((r - abs(a)) * .85) + 2
                for b in range(h):
                    n = noise(a, b, j)
                    col = "#1f4a48" if b < 2 else "#2f6b58" if n > 90 else "#3f8a68"
                    if a > r * .3:
                        col = "#1f4a48" if n > 60 else "#2f6b58"
                    im.putpixel((20 + a, y - b), (*rgb(col[1:]), 255))
                if h > 3 or n > 160:
                    for b in range(max(0, h - 2 - noise(a, j) % 2), h + 1):
                        im.putpixel((20 + a, y - b), (*rgb("f4fcff" if a < r * .4 else "b9d8ee"), 255))
        d.line((20, 1, 20, 4), "#eafcff")
    return im


def plant(v):
    s = v.style
    c, y = 16, 18
    if s == OAK:
        v.cyl(c, y, 0, 10, 7, "wood", 0, r1=8, bands={2: ("metal", 0), 3: ("metal", -1), 8: ("metal", 0)}, cap="brown")
    elif s == WHEAT:
        v.cyl(c, y, 0, 8, 5.6, "clay", 0, r1=8, cap="brown")
        v.cyl(c, y, 8, 10, 8.6, "clay", 1, cap="brown")
        for x in range(8, 25):
            v.front_at(x, 5, "linen", 0 if x % 3 else -4)
    elif s == NAVY:
        v.cyl(c, y, 0, 10, 8, "wood", 0, r1=8.4, bands={z: ("rope", 0 if z % 2 else -2) for z in (3, 4, 5, 6)}, cap="brown")
    elif s == CEDAR:
        v.cyl(c, y, 0, 1, 5, "gold", 0)
        v.ball(c, y, 6, 8, 8, 6, "teal", 0)
        v.cyl(c, y, 10, 12, 6, "gold", 0, cap="brown")
        for x in range(8, 25):
            v.front_at(x, 6, "gold" if x % 4 < 2 else "linen", 0)
            v.front_at(x, 7, "linen" if x % 4 < 2 else "gold", 0)
    else:
        v.cyl(c, y, 0, 9, 8, "iron", 0, r1=8.6, bands={2: ("steel", 0), 7: ("steel", 0)}, cap="snow")
    v.board(c, y + 1, 8, leaves(s), 9)


# ---------------------------------------------------------------- tapetes

def rug_image(style, wide=64, tall=64):
    im = Image.new("RGBA", (64, 64))
    d = ImageDraw.Draw(im)
    p = {k: ramp("#" + c) for k, c in zip(NAMES_OF, PALETTES[style].split())}
    ink = INK[style]

    def col(name, l=0):
        return (*p[name][5 + l], 255)
    if style == FROST:
        # Pele inteira de urso branco.
        shape = [(20, 12), (26, 8), (28, 3), (36, 3), (38, 8), (44, 12), (55, 8), (60, 13), (52, 22), (51, 40),
                 (60, 50), (55, 57), (43, 50), (36, 53), (32, 59), (28, 53), (21, 50), (9, 57), (4, 50), (13, 40), (12, 22), (4, 13), (9, 8)]
        d.polygon(shape, "#eef4f2")
        for _ in range(2):
            src = im.copy()
            for x in range(1, 63):
                for y in range(1, 63):
                    if src.getpixel((x, y))[3] == 0 and noise(x, y, _) < 90:
                        if any(src.getpixel(q)[3] for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1))):
                            im.putpixel((x, y), (238, 244, 242, 255))
        src = im.copy()
        tones = ["f8fcfa", "e6ecea", "ccd8de", "a9bccc", "8298b0"]
        for x in range(64):
            for y in range(64):
                if not src.getpixel((x, y))[3]:
                    continue
                edge = next((r for r in range(1, 7) if any(not (0 <= x + a * r < 64 and 0 <= y + b * r < 64) or not src.getpixel((x + a * r, y + b * r))[3]
                                                         for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)))), 7)
                n = noise(x // 2, (y + x % 2) // 3, 4)
                t = (n % 3 == 0) + (edge < 4) + (edge < 2) + (n > 235)
                im.putpixel((x, y), (*rgb(tones[min(4, t)]), 255))
        d.ellipse((26, 4, 38, 15), "#f8fcfa", "#a9bccc")
        d.point([(29, 8), (35, 8)], "#2b2436")
        d.rectangle((30, 4, 34, 6), "#5a4a58")
        d.ellipse((25, 11, 28, 14), "#ccd8de")
        d.ellipse((36, 11, 39, 14), "#ccd8de")
        for x in (32,):
            d.line((x, 18, x, 48), "#ccd8de")
        return im
    if style == NAVY:
        # Redondo, com cabo trançado e rosa dos ventos.
        for x in range(64):
            for y in range(64):
                r = ((x - 31.5) ** 2 + (y - 31.5) ** 2) ** .5
                weave = -1 if (x + y) % 3 == 0 else 0
                if r <= 30.6:
                    if r > 26.6:
                        import math
                        a = int((math.atan2(y - 31.5, x - 31.5) + math.pi) * 14)
                        c = col("accent", 1 if (a + int(r)) % 3 else -3)
                    elif r > 24:
                        c = col("cloth", weave - 1)
                    elif r > 22:
                        c = col("linen", 0)
                    else:
                        c = col("cloth", weave)
                    if r > 30:
                        c = (*rgb(ink), 255)
                    im.putpixel((x, y), c)
        cx = 31.5
        for a, b, L in ((0, -1, 20), (1, 0, 20), (0, 1, 20), (-1, 0, 20), (.7, -.7, 13), (.7, .7, 13), (-.7, .7, 13), (-.7, -.7, 13)):
            w = 4 if L > 15 else 3
            d.polygon([(cx, cx), (cx - b * w + a * w, cx + a * w + b * w), (cx + a * L, cx + b * L)], col("accent", 1) if L > 15 else col("metal", -1))
            d.polygon([(cx, cx), (cx + b * w + a * w, cx - a * w + b * w), (cx + a * L, cx + b * L)], col("linen", 1) if L > 15 else col("metal", 1))
        d.ellipse((28, 28, 35, 35), col("second"), rgb(ink))
        d.point((30, 30), "#ffffff")
        return im
    x0, y0, x1, y1 = 3, 5, 60, 58
    for y in range(y0, y1 + 1, 2):
        d.line((x0 - 3, y, x1 + 3, y), col("linen", -1))
        d.line((x0 - 3, y, x0 - 3, y), col("linen", -3))
    d.rectangle((x0, y0, x1, y1), col("cloth"), rgb(ink))
    for x in range(x0 + 1, x1):
        for y in range(y0 + 1, y1):
            if noise(x // 2, y) < 40:
                im.putpixel((x, y), col("cloth", -1))
    for n, (name, l) in enumerate((("cloth", 1), ("gold", 0), ("second", 0), ("second", 0), ("gold", -1))):
        c = col("metal", l) if name == "gold" else col(name, l)
        d.rectangle((x0 + 1 + n, y0 + 1 + n, x1 - 1 - n, y1 - 1 - n), outline=c)
    for x in range(x0 + 6, x1 - 4, 5):
        for y in (y0 + 3, y1 - 4):
            d.rectangle((x, y, x + 1, y + 1), col("linen", 0))
    for y in range(y0 + 7, y1 - 6, 5):
        for x in (x0 + 3, x1 - 4):
            d.rectangle((x, y, x + 1, y + 1), col("linen", 0))

    def stamp(rows, x, y, flip=False):
        k = {"a": col("accent"), "A": col("accent", 2), "b": col("accent", -2), "g": col("metal"), "G": col("metal", 3)}
        for j, row in enumerate(rows[::-1] if flip else rows):
            for i, ch in enumerate(row):
                if ch in k:
                    im.putpixel((x + i, y + j), k[ch])
    if style == OAK:
        d.ellipse((17, 17, 46, 46), col("cloth", -2), col("metal"))
        d.ellipse((20, 20, 43, 43), None, col("accent", -1))
        # Árvore da corte: tronco, copa e raízes.
        d.line((31, 30, 31, 40), col("metal", -2), 3)
        for a in (-5, 5):
            d.line((31, 38, 31 + a, 41), col("metal", -2))
            d.line((31, 33, 31 + a, 29), col("metal", -2))
        for x, y, r in ((31, 25, 5), (25, 28, 4), (37, 28, 4)):
            d.ellipse((x - r, y - r, x + r, y + r), col("accent", -2))
            d.ellipse((x - r, y - r, x + r - 2, y + r - 2), col("accent", 0))
            d.point([(x - 2, y - 2), (x, y - 3), (x - 1, y)], col("accent", 3))
        for x, y in ((12, 13), (45, 13), (12, 43), (45, 43)):
            stamp(MOTIFS["leaf"], x, y)
        for x in (28,):
            stamp(MOTIFS["leaf"], x, 10 - 1)
            stamp(MOTIFS["leaf"], x, 47)
    elif style == WHEAT:
        for r, c in ((15, col("metal", -2)), (13, col("second")), (10, col("second", 2)), (6, col("linen"))):
            d.polygon([(31.5 + (r if k % 2 == 0 else r * .72) * a, 31.5 + (r if k % 2 == 0 else r * .72) * b) for k, (a, b) in enumerate(
                ((0, -1), (.38, -.92), (.7, -.7), (.92, -.38), (1, 0), (.92, .38), (.7, .7), (.38, .92), (0, 1), (-.38, .92), (-.7, .7), (-.92, .38), (-1, 0), (-.92, -.38), (-.7, -.7), (-.38, -.92)))], c)
        d.ellipse((28, 28, 35, 35), col("cloth", 1))
        for x in (12, 45):
            stamp(MOTIFS["wheat"], x, 13)
            stamp(MOTIFS["wheat"], x, 41, True)
        for x in (28,):
            stamp(["a.....a", "Aa...aA", ".Aa.aA.", "..AaA..", "...b..."], x, 11)
            stamp(["a.....a", "Aa...aA", ".Aa.aA.", "..AaA..", "...b..."], x, 48, True)
    else:
        for r, c in ((22, "metal"), (20, "second"), (15, "metal"), (13, "cloth"), (8, "metal"), (6, "linen"), (3, "second")):
            d.polygon([(31.5, 31.5 - r), (31.5 + r, 31.5), (31.5, 31.5 + r), (31.5 - r, 31.5)], col(c, 0))
        for x in range(12, 52):
            for y in range(12, 52):
                q = abs(x - 31.5) + abs(y - 31.5)
                if 16 < q < 20 and (x - y) % 5 == 0:
                    im.putpixel((x, y), col("linen"))
                if 9 < q < 13 and (x + y) % 4 == 0:
                    im.putpixel((x, y), col("accent", 2))
        for x, y in ((15, 16), (48, 16), (15, 47), (48, 47)):
            for r, c in ((6, "metal"), (4, "second"), (2, "linen")):
                d.polygon([(x, y - r), (x + r, y), (x, y + r), (x - r, y)], col(c))
    return im


def rug(v):
    im = rug_image(v.style)
    v.flat = im


# -------------------------------------------------------- trabalho e carga

def counter(v):
    s = v.style
    x0, x1, y0, y1, h = 1, 62, 7, 25, 14
    carcass(v, x0 + 1, y0 + 1, 0, x1 - 1, y1 - 1, h - 1)
    for x in range(x0 + 1, x1):
        for z in range(2, h - 1):
            u = (x - x0 - 1) % 20
            e = min(u, 19 - u, z - 2, h - 2 - z)
            if s == CEDAR:
                p = abs(u - 9.5) + abs(z - 7.5)
                m, l = ("gold", 0) if e == 0 or 3.5 < p < 5 else ("accent", 0) if p < 3 else ("teal", -1)
                v.front_at(x, z, m, l)
            elif s == WHEAT:
                v.front_at(x, z, *(("wood", -2) if e == 0 else ("cloth", 0) if e == 1 else ("linen", -1)))
            elif e == 0 and s != FROST:
                v.front_at(x, z, "wood", -3)
            elif e == 1 and s != FROST:
                v.front_at(x, z, "wood" if s == OAK else "linen", 2 if s == OAK else -1)
    for x in (8, 28, 48):
        if s == OAK:
            v.mark(x, 11, "leaf")
        elif s == NAVY:
            v.mark(x, 11, "anchor")
        elif s == FROST:
            v.mark(x, 11, "flake")
        elif s == WHEAT:
            v.front(x, 10, ["a.a.a.a", ".aAaAa.", "..aAa..", "...b..."], v.key)
    slab(v, x0, y0, h, x1, y1 + 1)
    # Balança, livro de contas e moedas.
    v.box(8, 11, h + 3, 20, 20, h + 4, "brown", 0)
    v.box(9, 12, h + 5, 19, 19, h + 5, "paper", 1)
    for y in (13, 15, 17):
        for x in list(range(10, 14)) + list(range(15, 19)):
            v.top_at(x, y, "paper", -3)
    v.cyl(46, 15, h + 3, h + 3, 4, "gold", -1)
    v.cyl(46, 15, h + 4, h + 13, .9, "gold", 0)
    v.box(39, 15, h + 12, 53, 15, h + 13, "gold", 1)
    for x in (39, 53):
        v.box(x, 15, h + 7, x, 15, h + 11, "gold", -2)
        v.cyl(x, 15, h + 6, h + 7, 3, "gold", 0)
    for x, y, k in ((28, 14, 3), (32, 18, 2), (27, 20, 1)):
        v.cyl(x, y, h + 3, h + 3 + k, 1.8, "gold", 1)


def workbench(v):
    s = v.style
    table_like(v, 1, 5, 62, 26, 13)
    v.wood(6, 8, 3, 57, 22, 4, mat="dark")
    v.box(12, 11, 5, 26, 20, 9, "bread", -1)
    v.roll(34, 52, 15, 7, 2.6, 2.6, "bread", 0)
    z = 16
    # Morsa, plaina, serra e aparas.
    v.box(3, 20, 10, 10, 28, 15, "iron", 0)
    v.box(4, 29, 11, 9, 30, 15, "iron", 1)
    v.roll(1, 12, 30, 13, 1, 1, "steel", 1)
    v.wood(20, 10, z, 33, 14, z + 3, mat="bread", lvl=1)
    v.box(26, 10, z + 4, 28, 14, z + 6, "dark", 1)
    v.box(30, 11, z + 4, 31, 13, z + 5, "steel", 1)
    for i in range(20):
        w = 2 + i // 6
        for k in range(w):
            v.top_at(38 + i, 18 + k, "steel", 1 if k else 3)
        v.top_at(38 + i, 18 + w, "iron", -3 if i % 2 else 0)
    v.box(56, 17, z, 60, 24, z + 1, "red" if s != NAVY else "gold", 0)
    v.box(44, 9, z, 53, 10, z + 1, "brown", 1)
    v.box(52, 7, z, 55, 12, z + 2, "steel", 0)
    for i in range(16):
        x, y = 14 + noise(i, 1) % 24, 16 + noise(i, 2) % 9
        v.top_at(x, y, "bread", 3)
        v.top_at(x + 1, y, "bread", 1)
    if s == OAK:
        v.mark(28, 15, "leaf")
    elif s == FROST:
        v.box(14, 22, z, 18, 25, z + 1, "white", 0)
    elif s == CEDAR:
        v.cyl(15, 11, z, z + 4, 2, "teal", 0)
    elif s == NAVY:
        for r in (4, 2.4):
            for x in range(8, 20):
                for y in range(7, 17):
                    if abs(((x - 14) ** 2 + (y - 11) ** 2) ** .5 - r) < .9:
                        v.vox[x, y, z] = ("rope", 0 if (x + y) % 3 else -2, None)
    else:
        v.cyl(14, 11, z, z + 4, 2.4, "clay", 0, cap="red")


def anvil(v):
    s = v.style
    v.cyl(15.5, 17, 0, 9, 9, "brown" if s != FROST else "stone", 0, r1=8.4,
          bands={2: ("iron", 0), 3: ("iron", -1), 7: ("iron", 0)}, cap="bread" if s != FROST else "snow")
    v.box(10, 14, 10, 21, 20, 11, "iron", -1)
    v.box(12, 15, 12, 19, 19, 13, "iron", -2)
    v.box(8, 13, 14, 24, 21, 18, "iron", 0)
    for i in range(8):
        r = 3.6 * (1 - i / 9)
        for y in range(round(17 - r), round(17 + r) + 1):
            for z in range(round(16 - r * .5), 19):
                v.vox[7 - i, y, z] = ("iron", 0, None)
    for x in range(8, 25):
        v.top_at(x, 13, "steel", 1)
        v.top_at(x, 17, "steel", 0 if noise(x, 5) > 90 else -2)
    # Martelo apoiado e marca da cidade.
    v.box(17, 15, 19, 21, 18, 21, "steel", 0)
    v.box(10, 16, 19, 16, 17, 20, "accent" if s in (WHEAT,) else "brown", 1)
    v.front(14, 17, ["aAa", ".a."], v.key)


def alchemy_table(v):
    s = v.style
    table_like(v, 1, 5, 62, 26, 13)
    z = 16
    # Prateleira ao fundo, alambique e frascos.
    if s != CEDAR:
        for x in (4, 59):
            v.wood(x - 1, 6, z, x + 1, 9, z + 14, grain="z")
        v.wood(3, 5, z + 9, 60, 11, z + 10, lvl=1)
        for i, x in enumerate(range(10, 56, 7)):
            flask(v, x, 8, z + 11, ["red", "blue", "leaf", "violet", "gold", "teal", "clay"][i], 2)
    flask(v, 12, 18, z, "leaf", 4.6)
    v.box(24, 14, z, 31, 21, z, "iron", 0)
    v.cyl(27.5, 17.5, z + 1, z + 3, 2, "fire", 2)
    for a, b in ((24, 14), (31, 14), (24, 21), (31, 21)):
        v.box(a, b, z, a, b, z + 4, "iron", 1)
    v.ball(27.5, 17.5, z + 9, 5, 4.6, 4.6, "violet", 1)
    v.cyl(27.5, 17.5, z + 13, z + 15, 1.8, "glass", 1)
    for i in range(14):
        v.box(29 + i, 17, z + 15 - i // 2, 29 + i, 18, z + 16 - i // 2, "metal", 1)
    flask(v, 43, 18, z, "blue", 3.4)
    v.cyl(53, 19, z, z + 3, 2.6, "stone", 0, r1=3.8, cap="leaf")
    for k in range(5):
        v.box(54 + k // 2, 18, z + 4 + k, 54 + k // 2, 18, z + 4 + k, "white", 0)
    for x in range(16, 23):
        for y in range(21, 26):
            v.top_at(x, y, "paper", 1 if y % 2 else -1)
    if s == CEDAR:
        for x, m in ((8, "gold"), (44, "second"), (54, "teal")):
            v.cyl(x, 9, z, z + 6, 2.4, m, 0, r1=1.6)
            v.ball(x, 9, z + 8, 2.4, 2.4, 2.2, "gold", 1)


def flask(v, x, y, z, mat, r):
    v.ball(x, y, z + r, r, r, r, mat, 1)
    v.cyl(x, y, z + int(2 * r) - 1, z + int(2 * r) + 1, max(.8, r * .36), "glass", 1, cap="bread")
    v.front_at(int(x - r * .4), int(z + r * 1.4), "white", 3)


def barrel(v):
    s = v.style
    c, y = 15.5, 17
    hoop = {OAK: "iron", WHEAT: "metal", NAVY: "rope", CEDAR: "gold", FROST: "steel"}[s]
    body = {OAK: "wood", WHEAT: "wood", NAVY: "wood", CEDAR: "wood", FROST: "wood"}[s]
    for z in range(21):
        r = 8.4 + 2 * (1 - ((z - 10) / 10.5) ** 2)
        band = z in (2, 3, 4, 16, 17, 18)
        for x in range(4, 28):
            for w in range(5, 30):
                a, b = (x - c) / r, (w - y) / r
                q = a * a + b * b
                if q > 1 or q < .5 and z < 19:
                    continue
                m, l = body, 0
                if band:
                    m, l = hoop, 1 - (z % 3) if s != NAVY else (0 if (x + w + z) % 3 else -2)
                elif s == WHEAT and z in (9, 10, 11):
                    m, l = "cloth", 0
                elif round(a * 6 + 6) % 3 == 0 and q > .8:
                    l = -2
                v.vox[x, w, z] = (m, l, (a, b, 0.0) if z < 20 else None)
    for x in range(8, 24):
        for w in range(10, 25):
            q = ((x - c) ** 2 + (w - y) ** 2) ** .5
            if q < 7:
                v.vox.pop((x, w, 20), None)
                m, l = "wood", 0 if (w - 10) % 5 else -3
                if s == CEDAR:
                    m, l = ("gold", 1) if noise(x, w) > 90 else ("bread", 0)
                elif s == WHEAT:
                    m, l = "accent", noise(x, w) % 3 - 1
                elif s == NAVY:
                    m, l = ("steel", noise(x, w // 2) % 4 - 1)
                elif s == FROST:
                    m, l = "snow", 0 if noise(x, w // 2) > 60 else -1
                v.vox[x, w, 19] = (m, l, None)
    if s == OAK:
        v.ball(20, 15, 20, 1.8, 1.8, 1.4, "bread", 1)
        v.front(12, 13, [".aAa.", "aaAab", ".aAb.", "..b.."], v.key)


def crate(v):
    s = v.style
    a, b, y0, y1, h = 4, 27, 6, 27, 16
    v.wood(a, y0, 0, b, y1, h, plank=5, grain="x")
    trim = {OAK: "dark", WHEAT: "dark", NAVY: "dark", CEDAR: "gold", FROST: "iron"}[s]
    for x in range(a, b + 1):
        for z in range(h + 1):
            e = min(x - a, b - x, z, h - z)
            diag = abs((x - a) * h / (b - a) - z) < 1.6
            if e < 2:
                for f in "sn":
                    v.front_at(x, z, trim, 1 if e == 0 else -1, f)
            elif diag and s in (OAK, WHEAT, FROST):
                for f in "sn":
                    v.front_at(x, z, trim, 0, f)
    for w in range(y0, y1 + 1):
        for z in range(h + 1):
            e = min(w - y0, y1 - w, z, h - z)
            if e < 2:
                v.side(w, z, ["q"], {"q": (trim, 1 if e == 0 else -1)})
    for x in range(a, b + 1):
        for w in range(y0, y1 + 1):
            if min(x - a, b - x, w - y0, y1 - w) < 2:
                v.top_at(x, w, trim, 1)
    if s == OAK:
        for x in range(7, 25):
            for w in range(9, 25):
                if noise(x // 2, w // 2) > 60:
                    v.vox[x, w, h + 1] = (["leaf", "fern", "red"][noise(x // 3, w // 3) % 3], 0, None)
    elif s == WHEAT:
        for i, (x, w) in enumerate(((9, 11), (15, 10), (21, 12), (11, 17), (18, 17), (22, 21), (9, 22), (15, 23))):
            v.ball(x, w, h + 1, 3.4, 3.2, 3, ["red", "gold", "red", "clay"][i % 4], 1)
    elif s == NAVY:
        v.mark(12, 12, "anchor")
        for r in (7, 5, 3):
            for x in range(5, 28):
                for w in range(7, 28):
                    if abs(((x - 15.5) ** 2 + (w - 16.5) ** 2) ** .5 - r) < 1:
                        v.vox[x, w, h + 1 + (r < 6)] = ("rope", 0 if (x + w) % 3 else -2, None)
    elif s == CEDAR:
        v.mark(12, 11, "tile")
        for i, (x, m) in enumerate(((9, "second"), (15, "cloth"), (21, "gold"))):
            v.roll_y(x + .5, 9, 24, h + 2, 3, 3, m, 0)
    else:
        pelt(v, 8, 10, 23, 24, h + 1, "white")


MODELS = {
    "bed": bed, "bed_double": bed, "wardrobe": wardrobe, "chest": chest, "bookshelf": bookshelf,
    "table": table, "table_long": table_long, "chair": chair, "stool": stool, "bench": bench,
    "weapon_rack": weapon_rack, "armor_stand": armor_stand, "showcase": showcase, "fireplace": fireplace,
    "lamp": lamp, "plant": plant, "rug": rug, "counter": counter, "workbench": workbench, "anvil": anvil,
    "alchemy_table": alchemy_table, "barrel": barrel, "crate": crate,
}
# kind: tamanho, sólido, à venda, função, espaços do baú, quadros, preço no Bastião.
CATALOG = {
    "bed": ([1, 2], True, True, "sleep", 0, 1, 900),
    "bed_double": ([2, 2], True, True, "sleep", 0, 1, 2200),
    "wardrobe": ([2, 1], True, True, "store", 20, 1, 1600),
    "chest": ([1, 1], True, True, "store", 12, 2, 800),
    "bookshelf": ([2, 1], True, True, "", 0, 1, 700),
    "table": ([1, 1], True, True, "", 0, 1, 250),
    "table_long": ([2, 1], True, True, "", 0, 1, 450),
    "chair": ([1, 1], False, True, "", 0, 1, 120),
    "stool": ([1, 1], False, True, "", 0, 1, 80),
    "bench": ([2, 1], False, True, "", 0, 1, 180),
    "weapon_rack": ([2, 1], True, True, "display", 0, 1, 1400),
    "armor_stand": ([1, 1], True, True, "display", 0, 1, 1800),
    "showcase": ([1, 1], True, True, "display", 0, 1, 1000),
    "fireplace": ([2, 1], True, True, "light", 0, 4, 1500),
    "lamp": ([1, 1], True, True, "light", 0, 4, 300),
    "plant": ([1, 1], True, True, "", 0, 1, 150),
    "rug": ([2, 2], False, True, "", 0, 1, 350),
    "counter": ([2, 1], True, False, "", 0, 1, 0),
    "workbench": ([2, 1], True, False, "", 0, 1, 0),
    "anvil": ([1, 1], True, False, "", 0, 1, 0),
    "alchemy_table": ([2, 1], True, False, "", 0, 1, 0),
    "barrel": ([1, 1], True, True, "", 0, 1, 60),
    "crate": ([1, 1], True, True, "", 0, 1, 60),
}
# O que cada âncora aceita e o tamanho do ícone nela, em pixels.
SLOTS = {
    "weapon_rack": [("weapon", 28), ("weapon", 28)],
    "armor_stand": [("helmet", 20), ("armor", 26), ("shield", 20)],
    "showcase": [("any", 26)],
}
SLIM = {"lamp": 12, "armor_stand": 12, "plant": 12, "chair": 8, "stool": 8, "barrel": 12, "showcase": 8}
TALL = ("wardrobe", "bookshelf", "fireplace", "weapon_rack")
# Iguais de qualquer lado: as quatro faces usam o mesmo desenho.
ROUND = ("lamp", "plant", "stool", "barrel")
LIGHTS = {"fireplace": (112, "#ff9a45"), "lamp": (88, "#ffc46b")}


def build_model(kind, style, frame=0):
    w, h = CATALOG[kind][0]
    v = Furniture(w, h, style)
    fn = MODELS[kind]
    fn(v, frame) if CATALOG[kind][5] > 1 else fn(v)
    return v


def lean_of(kind, facing):
    return 2 if facing == "e" and kind in TALL else SLIM.get(kind, LEAN)


def sprite(v, kind, facing, shadow=True):
    if v.flat:
        turned = v.flat.rotate({"s": 0, "e": 90, "n": 180, "w": 270}[facing])
        return turned, 0, 0
    return v.render(facing, shadow, True, lean_of(kind, facing))


def build_atlas():
    art = {}
    anchors, lights = {}, {}
    for kind, (size, *_rest) in CATALOG.items():
        frames = CATALOG[kind][5]
        for style in STYLES:
            for f in range(frames):
                v = build_model(kind, style, f)
                front = sprite(v, kind, "s") if kind in ROUND else None
                for face in FACINGS:
                    art.setdefault((kind, style, face), []).append(front or sprite(v, kind, face))
                    if f == 0:
                        lean = lean_of(kind, face)
                        if kind in SLOTS:
                            anchors.setdefault(kind, {}).setdefault(face, [
                                [round(c) for c in v.project(v.points[f"slot{i}"], face, lean)] for i in range(len(SLOTS[kind]))])
                        if "light" in v.points:
                            lights[kind, style, face] = [round(c) for c in v.project(v.points["light"], "s" if front else face, lean)]
    return art, anchors, lights


def pack(art):
    """Prateleiras por altura. Imagens iguais ocupam um lugar só."""
    unique = {}
    for key, frames in art.items():
        for im, _, _ in frames:
            unique.setdefault((im.size, im.tobytes()), im)
    width, x, y, row = 2048, 0, 0, 0
    spots = {}
    for key, im in sorted(unique.items(), key=lambda e: (-e[1].height, -e[1].width, e[0][1])):
        if x + im.width > width:
            x, y, row = 0, y + row + 1, 0
        spots[key] = (x, y)
        x += im.width + 1
        row = max(row, im.height)
    atlas = Image.new("RGBA", (width, y + row + 1))
    for key, im in unique.items():
        atlas.paste(im, spots[key])
    return atlas, {k: [[*spots[im.size, im.tobytes()], *im.size, ox, oy] for im, ox, oy in frames] for k, frames in art.items()}


def write_json(path, data):
    """Uma linha por móvel e por desenho, para o diff continuar legível."""
    def dump(value, depth):
        if isinstance(value, dict) and depth < 3 and value:
            pad = "\t" * (depth + 1)
            return "{\n" + ",\n".join(f"{pad}{json.dumps(k)}: {dump(x, depth + 1)}" for k, x in value.items()) + "\n" + "\t" * depth + "}"
        return json.dumps(value, ensure_ascii=False)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(dump(data, 0) + "\n", encoding="utf-8", newline="\n")


def catalog_json(places, anchors, lights):
    kinds, sprites = {}, {}
    for kind, (size, solid, sold, use, store, frames, _) in CATALOG.items():
        k = {"name": KIND_NAMES[kind], "size": size, "solid": solid, "sold": sold, "function": use, "frames": frames}
        if store:
            k["storage"] = store
        if kind == "rug":
            k["layer"] = "floor"
        if kind in SLOTS:
            k["slots"] = {f: [{"pos": p, "accepts": a, "size": n} for p, (a, n) in zip(pts, SLOTS[kind])] for f, pts in anchors[kind].items()}
        if kind in LIGHTS:
            radius, color = LIGHTS[kind]
            k["light"] = {"radius": radius, "color": color, "colors": {FROST: "#9fdcff"} if kind == "lamp" else {},
                          "pos": {st: {f: lights[kind, st, f] for f in FACINGS} for st in STYLES}}
        kinds[kind] = k
        sprites[kind] = {st: {f: places[kind, st, f] for f in FACINGS} for st in STYLES}
    return {"_doc": "Gerado por tools/build_furniture.py. sprites: kind > estilo > face > quadros [x, y, w, h, dx, dy]; dx e dy partem do canto noroeste da célula noroeste.",
            "styles": STYLES, "kinds": kinds, "sprites": sprites}


KIND_NAMES = {
    "bed": "Cama", "bed_double": "Cama de casal", "wardrobe": "Armário", "chest": "Baú", "bookshelf": "Estante",
    "table": "Mesa", "table_long": "Mesa longa", "chair": "Cadeira", "stool": "Banqueta", "bench": "Banco",
    "weapon_rack": "Suporte de armas", "armor_stand": "Estande de armadura", "showcase": "Mostrador",
    "fireplace": "Lareira", "lamp": "Luminária", "plant": "Planta", "rug": "Tapete", "counter": "Balcão",
    "workbench": "Bancada", "anvil": "Bigorna", "alchemy_table": "Mesa de alquimia", "barrel": "Barril", "crate": "Caixote",
}


def main():
    art, anchors, lights = build_atlas()
    atlas, places = pack(art)
    atlas.save(TILES / "furniture.png", optimize=True)
    write_json(TILES / "furniture.json", catalog_json(places, anchors, lights))
    print(f"furniture.png {atlas.size}, {len(art)} desenhos")
    from furniture_items import write_items
    write_items(ROOT, CATALOG, STYLES, lambda kind, style: sprite(build_model(kind, style), kind, "s", False)[0], write_json)
    for a in sys.argv[1:]:
        if a.startswith("--sheets="):
            from furniture_sheets import sheets
            sheets(Path(a.split("=", 1)[1]), art, anchors)


if __name__ == "__main__":
    main()
