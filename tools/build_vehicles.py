"""Veículos das paradas de viagem: 4 carroças, 1 trenó, 3 barcos e as peças
de sinalização do cais.

Cada modelo é montado em volume (x para leste, y para o sul, z para cima) e
desenhado na mesma projeção das casas: o topo recua para cima e para a
esquerda, então aparecem o tampo, a face sul e a face leste. Sem IA e sem
serviço externo; só numpy e Pillow.

  python tools/build_vehicles.py

Saída: assets/tiles/vehicles.png e vehicles.json (quadro, base e recorte).
O pivô de todo quadro é o meio da borda sul da base física.
"""
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parents[1] / "assets/tiles"
FRAME = (208, 176)
PIVOT = (112, 166)
COLS = 4
LEAN = 0.3
SIZE = (190, 72, 118)          # volume em pixels
OX, OY = 40, 6                 # folga do volume para a esquerda e para o norte
OUTLINE = (34, 22, 30, 255)


def ramp(*hexes):
    return [tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) for h in hexes]


# Do escuro ao claro.
MATS = {
    "oak": ramp("3a2420", "573426", "78492e", "9a6338", "bd8447", "d9a75f"),
    "dark": ramp("241a22", "36252a", "4c3230", "664338", "825743", "9d7053"),
    "pale": ramp("4a3230", "6e4a3a", "946848", "b98c5c", "d8b179", "efd19a"),
    "blue": ramp("1b2440", "263a63", "31558a", "4175ad", "5f9bcb", "93c5e2"),
    "green": ramp("182c22", "21442c", "2f6238", "448247", "68a35a", "99c579"),
    "red": ramp("3d1420", "631c26", "8c2a2c", "b43f35", "d4614a", "ec9070"),
    "ochre": ramp("5a3120", "82491f", "ae6b28", "d08f38", "e8b355", "f8d684"),
    "orange": ramp("5c2318", "8a3a1c", "bb5722", "dd7a30", "f29c49", "ffc77c"),
    "cream": ramp("6b5648", "917a63", "b7a081", "d6c29d", "ece0bd", "fbf5dc"),
    "teal": ramp("123a40", "19595c", "23807c", "37aa9c", "68d0ba", "a8eed8"),
    "iron": ramp("20222e", "343845", "4e5463", "717a8a", "9ba6b3", "d0dae0"),
    "gold": ramp("5c3a1c", "8a5a22", "bd852c", "e2b040", "f7d766", "fff3a8"),
    "clay": ramp("4a221c", "713424", "9a4d30", "c06c42", "dc9160", "f0b98a"),
    "rope": ramp("4c3524", "6f5033", "967246", "b8945d", "d6b67c", "ecd6a2"),
    "fur": ramp("3a2c2c", "574340", "7b6358", "a18a79", "c8b6a2", "ebe0d0"),
    "white": ramp("5a6a86", "8094ae", "a9bccf", "cbdae5", "e6f0f5", "ffffff"),
    "ice": ramp("24507a", "3a7dac", "5cabd3", "8cd3ec", "c0f0fa", "f4ffff"),
    "glow": ramp("d67828", "f0a038", "ffc850", "ffe27c", "fff4b4", "ffffe4"),
    "hole": ramp("1c141c", "241a22", "2c2028", "34262c", "3c2c30", "443236"),
    "net": ramp("2a4038", "3a5a4c", "507664", "6c9480", "90b49c", "b8d4bc"),
}
NAMES = list(MATS)
ICONS = {
    "leaf": ["....#....", "..#.#.#..", ".#######.", "..#####..", "#########",
             ".#######.", "...###...", "....#....", "....#...."],
    "wheat": ["....#....", "...###...", ".#..#..#.", ".##.#.##.", "..#####..",
              ".#..#..#.", ".##.#.##.", "..#####..", "....#....", "....#...."],
    "wheel": ["..#####..", ".#..#..#.", "#.#.#.#.#", "#..###..#", "#########",
              "#..###..#", "#.#.#.#.#", ".#..#..#.", "..#####.."],
    "sun": ["....#....", ".#..#..#.", "..#####..", "..#####..", "#########",
            "..#####..", "..#####..", ".#..#..#.", "....#...."],
    "snow": ["....#....", ".#.###.#.", "..#.#.#..", ".#.###.#.", "#########",
             ".#.###.#.", "..#.#.#..", ".#.###.#.", "....#...."],
    "anchor": ["...###...", "...#.#...", "...###...", ".#######.", "....#....",
               "....#....", "#...#...#", "##..#..##", ".#######.", "...###..."],
}


class Volume:
    def __init__(self):
        self.mat = np.zeros(SIZE, np.uint8)
        self.tone = np.zeros(SIZE, np.int8)
        self.flat = np.zeros(SIZE, np.int8)   # nível fixo de luz (0 = pela forma)
        self.x, self.y, self.z = np.ogrid[:SIZE[0], :SIZE[1], :SIZE[2]]
        self.x = self.x - OX
        self.y = self.y - OY

    def put(self, mask, mat, tone=0, flat=0):
        mask = np.broadcast_to(mask, SIZE)
        self.mat[mask] = NAMES.index(mat) + 1
        self.tone[mask] = np.broadcast_to(tone, SIZE)[mask]
        self.flat[mask] = flat

    def cut(self, mask):
        self.mat[np.broadcast_to(mask, SIZE)] = 0

    def box(self, x0, x1, y0, y1, z0, z1, mat, plank="", step=5, tone=0):
        m = ((self.x >= x0) & (self.x < x1) & (self.y >= y0) & (self.y < y1)
             & (self.z >= z0) & (self.z < z1))
        t = np.zeros(SIZE, np.int8) + tone
        for axis in plank:
            g, o = {"x": (self.x, x0), "y": (self.y, y0), "z": (self.z, z0)}[axis]
            t = t - 2 * (((g - o) % step) == step - 1)
        self.put(m, mat, t)

    def ball(self, cx, cy, cz, rx, ry, rz, mat, tone=0):
        self.put(((self.x - cx) / rx) ** 2 + ((self.y - cy) / ry) ** 2
                 + ((self.z - cz) / rz) ** 2 <= 1, mat, tone)

    def line(self, a, b, r, mat, wrap=0):
        n = int(max(abs(b[i] - a[i]) for i in range(3))) + 1
        for i in range(n + 1):
            t = i / n
            p = [a[j] + (b[j] - a[j]) * t for j in range(3)]
            self.ball(*p, r, r, r, mat, -2 if wrap and i % wrap == 0 else 0)

    def wheel(self, cx, cz, y, r, mat, tire="iron", spokes=8, w=3):
        dx, dz = self.x - cx, self.z - cz
        d = np.sqrt(dx * dx + dz * dz)
        slab = (self.y >= y) & (self.y < y + w)
        self.put(slab & (d <= r + .3) & (d > r - 1.4), tire)
        self.put(slab & (d <= r - 1.4) & (d > r - 3.6), mat, 1)
        ang = np.arctan2(dz, dx) * spokes / (2 * math.pi)
        near = np.abs(ang - np.round(ang)) * 2 * math.pi / spokes * d < 1.0
        self.put((self.y >= y) & (self.y < y + w - 1) & (d <= r - 3) & near, mat)
        self.put((self.y >= y) & (self.y < y + w + 1) & (d <= 2.8), "gold" if r > 9 else tire)

    def icon(self, name, x0, y, z1, mat, scale=1, thick=1):
        for r, line in enumerate(ICONS[name]):
            for c, ch in enumerate(line):
                if ch == "#":
                    self.put((self.x >= x0 + c * scale) & (self.x < x0 + (c + 1) * scale)
                             & (self.y >= y) & (self.y < y + thick)
                             & (self.z <= z1 - r * scale) & (self.z > z1 - (r + 1) * scale), mat, 0, 4)

    def flag(self, x, y, z0, z1, w, h, mat, icon, icon_mat, pole="oak"):
        """Mastro com flâmula bifurcada, voltada para o sul."""
        self.box(x, x + 2, y, y + 2, z0, z1, pole)
        self.ball(x + .5, y + .5, z1 + 1, 1.9, 1.9, 1.9, "gold")
        top = z1 - 2
        dx, dz = self.x - x - 2, top - self.z
        notch = np.abs(dz - h / 2) > (dx - (w - h / 2.6))
        wave = np.round(np.sin(dx / 4.0) * 1.0)
        m = ((dx >= 0) & (dx < w) & (dz >= 0) & (dz < h) & notch
             & (self.y >= y + wave) & (self.y < y + 1 + wave))
        self.put(m, mat, (dz < 1).astype(np.int8) - (dz >= h - 1) - (np.sin(dx / 4.0) < -.5), 3)
        self.icon(icon, x + 4, y + 2, top - (h - len(ICONS[icon])) // 2, icon_mat)

    def crate(self, x, y, z, w, d, h, mat="pale"):
        self.box(x, x + w, y, y + d, z, z + h, mat, "z", 4)
        for a, b in ((x, x + 2), (x + w - 2, x + w)):
            self.box(a, b, y + d - 1, y + d + 1, z, z + h, mat, tone=1)
        self.box(x, x + w, y + d - 1, y + d + 1, z + h - 2, z + h, mat, tone=1)

    def sack(self, x, y, z, s=1.0, mat="cream"):
        self.ball(x, y, z + 5 * s, 6.5 * s, 5.5 * s, 6 * s, mat)
        self.ball(x, y, z + 11 * s, 1.8, 1.8, 2, "rope")
        self.ball(x, y, z + 13 * s, 3, 2.6, 2, mat, 1)

    def barrel(self, x, y, z, r=5.5, h=12, mat="oak", band="iron"):
        d = np.sqrt((self.x - x) ** 2 + (self.y - y) ** 2)
        rel = (self.z - z) / h
        rad = r - 1.4 * (2 * rel - 1) ** 2
        m = (self.z >= z) & (self.z < z + h) & (d <= rad)
        self.put(m, mat, -((np.floor(self.x - x) % 4) == 0).astype(np.int8))
        for b in (z + 2, z + h - 3):
            self.put((self.z >= b) & (self.z < b + 1.5) & (d <= rad + .4), band)

    def jar(self, x, y, z, s=1.0, mat="clay", band="teal"):
        self.ball(x, y, z + 6 * s, 5.2 * s, 5.2 * s, 6.5 * s, mat)
        self.ball(x, y, z + 12.5 * s, 2.4 * s, 2.4 * s, 2, mat)
        self.ball(x, y, z + 14.5 * s, 3.2 * s, 3.2 * s, 1.2, mat, 1)
        d = np.sqrt((self.x - x) ** 2 + (self.y - y) ** 2)
        self.put((self.mat == NAMES.index(mat) + 1) & (d < 7) & (np.abs(self.z - z - 7 * s) < 1), band)

    def lantern(self, x, y, z, glow="glow", r=1):
        h = 4 + r * 2
        self.box(x - r - 1, x + r + 2, y - r - 1, y + r + 2, z, z + 1, "iron")
        self.box(x - r, x + r + 1, y - r, y + r + 1, z + 1, z + h, glow, tone=1)
        self.box(x - r - 1, x + r + 2, y - r - 1, y + r + 2, z + h, z + h + 1, "iron")
        self.ball(x + .5, y + .5, z + h + 2, 1.2, 1.2, 1.5, "iron")


# --- carroças --------------------------------------------------------------------

def chassis(v, body, wheel, trim, z=12, wall=9, x0=24, x1=94, r=11, planks=5):
    """Rodas, caixa e varais. A frente aponta para oeste."""
    front, back = x0 + 13, x1 - 13
    for cx in (front, back):
        v.wheel(cx, r, 1, r, wheel)
    v.box(front - 2, front + 2, 3, 28, r - 2, r + 2, "dark")
    v.box(back - 2, back + 2, 3, 28, r - 2, r + 2, "dark")
    v.box(x0, x1, 5, 26, z, z + 3, "dark", "x", 6)
    v.box(x0, x1, 24, 26, z + 2, z + wall + 3, body, "z", planks)
    v.box(x0, x1, 5, 7, z + 2, z + wall + 3, body, "z", planks)
    v.box(x0, x0 + 2, 5, 26, z + 2, z + wall + 3, body, "z", planks)
    v.box(x1 - 2, x1, 5, 26, z + 2, z + wall + 3, body, "z", planks)
    v.box(x0 - 1, x1 + 1, 25, 27, z + wall + 2, z + wall + 4, trim, tone=1)
    v.box(x0 - 1, x1 + 1, 4, 6, z + wall + 2, z + wall + 4, trim, tone=1)
    v.box(x1 - 1, x1 + 1, 4, 27, z + wall + 2, z + wall + 4, trim, tone=1)
    for x in (x0, (x0 + x1) // 2 - 1, x1 - 2):
        v.box(x, x + 2, 26, 27, z + 1, z + wall + 3, "iron")
    for y in (10, 21):
        v.line((x0, y, z + 1), (x0 - 23, y, 3), 1.2, wheel)
    v.box(x0 - 20, x0 - 18, 10, 22, 3, 6, wheel)
    for cx in (front, back):
        v.wheel(cx, r, 27, r, wheel)


def tilt(v, mat, x0, x1, z0, h, rib=14, y0=5, y1=27):
    """Lona em arco, aberta nas pontas."""
    cy, ry = (y0 + y1) / 2 - .5, (y1 - y0) / 2
    dx = (self_x := v.x) - x0
    sag = 1.2 * np.abs(np.sin(dx * math.pi / rib))
    outer = ((v.y - cy) / ry) ** 2 + ((v.z - z0) / (h - sag)) ** 2 <= 1
    inner = ((v.y - cy) / (ry - 2)) ** 2 + ((v.z - z0) / (h - 3)) ** 2 <= 1
    span = (self_x >= x0) & (self_x < x1) & (v.z >= z0 - 3)
    seam = ((dx % rib) == 0).astype(np.int8)
    v.put(outer & span, mat, -seam * 2)
    skirt = (np.abs(v.y - cy) >= ry - 1.5) & (np.abs(v.y - cy) < ry + .5) & (v.z >= z0 - 4) & (v.z < z0 + 1)
    v.put(skirt & (self_x >= x0) & (self_x < x1) & ((v.z > z0 - 3) | (dx % 7 < 4)), mat, 1)
    v.put(inner & span & (self_x >= x1 - 5), "hole")
    v.cut(inner & (self_x >= x1 - 3) & (self_x < x1) & (v.z >= z0 - 3))
    v.put(outer & ~inner & (self_x >= x1 - 2) & (self_x < x1 + 1) & (v.z >= z0), mat, 2)


def awning(v, mat, x0, x1, z, peak, stripe=None, y0=2, y1=30, posts="oak"):
    """Toldo de duas águas sobre quatro esteios."""
    for x in (x0 + 2, x1 - 4):
        for y in (y0 + 4, y1 - 6):
            v.box(x, x + 2, y, y + 2, 20, z + 2, posts)
    cy = (y0 + y1) / 2
    top = z + peak * (1 - np.abs(v.y - cy) / (cy - y0))
    m = (v.x >= x0) & (v.x < x1) & (v.y >= y0) & (v.y < y1) & (v.z <= top) & (v.z > top - 2.4)
    v.put(m, mat)
    if stripe:
        v.put(m & (((v.x - x0) // 7) % 2 == 1), stripe)
    drop = (v.x >= x0) & (v.x < x1) & (v.y >= y1 - 1) & (v.y < y1) & (v.z <= z + 1) \
        & (v.z > z - 3 - 2 * (((v.x - x0) % 7) < 5))
    v.put(drop, mat, 0)
    if stripe:
        v.put(drop & (((v.x - x0) // 7) % 2 == 1), stripe, 0)
    side = (v.x >= x1 - 1) & (v.x < x1) & (v.y >= y0) & (v.y < y1) & (v.z <= top) & (v.z > z - 3)
    v.put(side, mat, -1)


def cart_bastiao():
    v = Volume()
    chassis(v, "oak", "oak", "iron")
    tilt(v, "green", 26, 92, 25, 23)
    v.lantern(96, 27, 14)
    v.flag(27, 27, 14, 74, 25, 15, "green", "leaf", "gold")
    return v


def cart_altarrubra():
    v = Volume()
    chassis(v, "pale", "oak", "oak", wall=11, planks=6)
    for x, y in ((32, 12), (43, 13), (35, 20), (47, 20)):
        v.sack(x, y, 16)
    v.sack(40, 16, 25)
    for x, y in ((62, 13), (74, 13), (85, 13), (65, 20), (78, 20)):
        v.sack(x, y, 14, .9, "ochre")
    awning(v, "red", 54, 96, 45, 9, "cream")
    v.box(50, 64, 26, 28, 13, 26, "cream")
    v.icon("wheat", 53, 28, 25, "red")
    for i in range(3):
        v.line((26 + i * 2, 26, 22), (23 + i * 4, 27, 40), .8, "gold")
        v.ball(23 + i * 4, 27, 41, 1.6, 1.6, 3.6, "gold", 1)
    return v


def cart_porto():
    v = Volume()
    chassis(v, "blue", "pale", "pale")
    v.crate(28, 8, 15, 15, 14, 14)
    v.crate(46, 9, 15, 13, 13, 12, "oak")
    v.crate(33, 9, 29, 12, 12, 10, "oak")
    v.barrel(69, 16, 15, 7, 17)
    v.barrel(84, 16, 15, 6.5, 14)
    # Rolo de corda na lateral e amarração da carga.
    d = np.sqrt((v.x - 59) ** 2 + (v.z - 17) ** 2)
    coil = (v.y >= 27) & (v.y < 30) & (d <= 7) & (d > 2.6)
    v.put(coil, "rope", -((np.floor(d) % 2) == 0).astype(np.int8))
    v.line((29, 24, 24), (45, 23, 40), .8, "rope", 3)
    v.line((45, 23, 40), (61, 24, 24), .8, "rope", 3)
    v.flag(91, 24, 14, 66, 25, 15, "blue", "wheel", "cream", "pale")
    return v


def cart_solmorto():
    v = Volume()
    chassis(v, "clay", "pale", "teal", wall=8)
    for x in (33, 45, 57):
        v.jar(x, 17, 15, 1.05)
    v.box(66, 90, 8, 24, 15, 24, "red", "x", 6)
    awning(v, "ochre", 40, 97, 46, 13, None)
    for x in range(42, 96, 9):
        v.ball(x, 30, 41, 1.5, 1.3, 1.8, "teal", 1)
    # Alforjes por fora da caixa.
    for x in (52, 66):
        v.box(x, x + 11, 26, 30, 12, 23, "ochre", tone=-1)
        v.box(x, x + 11, 29, 31, 18, 24, "red")
        v.box(x + 4, x + 7, 30, 32, 16, 20, "gold")
    # Arreios de camelo presos aos varais.
    v.box(3, 21, 8, 25, 4, 9, "red", "x", 6)
    v.ball(5, 16, 10, 2.5, 6, 5, "ochre")
    v.ball(19, 16, 10, 2.5, 6, 5, "ochre")
    v.line((5, 21, 7), (20, 22, 7), 1.1, "teal")
    for x in (6, 12, 18):
        v.ball(x, 23, 4, 1.8, 1.6, 2.4, "teal", 1)
    v.flag(35, 26, 14, 72, 25, 15, "cream", "sun", "teal")
    return v


def sled_fortefrio():
    v = Volume()
    for y in (3, 25):
        # Patim que sobe em curva na proa.
        for i in range(100):
            x = 96 - i
            z = 1 + (max(0, i - 74) / 26) ** 2 * 20
            v.box(x, x + 1.4, y, y + 3, z, z + 2.4, "iron", tone=2)
        for x in (36, 58, 82):
            v.box(x, x + 3, y, y + 3, 3, 11, "dark")
    v.line((0, 4, 21), (0, 27, 21), 1.6, "dark")
    v.box(22, 96, 3, 28, 10, 14, "oak", "x", 7)
    v.box(22, 96, 26, 28, 13, 21, "oak", "z", 4)
    v.box(22, 96, 3, 5, 13, 21, "oak", "z", 4)
    v.box(94, 96, 3, 28, 13, 31, "oak", "z", 5)
    v.box(21, 97, 26, 29, 21, 23, "white")
    v.box(93, 97, 2, 29, 31, 33, "white")
    # Fardos, mantas e peles.
    v.crate(28, 7, 14, 17, 16, 12, "dark")
    v.box(27, 46, 6, 25, 26, 28, "white")
    v.ball(60, 16, 20, 14, 10, 9, "fur")
    for i in range(3):
        v.box(50 + i * 7, 54 + i * 7, 5, 28, 14, 30 - abs(i - 1) * 2, "blue" if i % 2 else "red")
    v.ball(84, 15, 21, 9, 10, 10, "fur", 1)
    v.box(76, 93, 6, 27, 14, 19, "blue", "x", 5)
    v.lantern(23, 26, 23)
    v.lantern(94, 26, 34)
    v.flag(48, 5, 14, 74, 25, 15, "blue", "snow", "white")
    return v


# --- barcos ----------------------------------------------------------------------

def hull(v, mat, trim, length=116, beam=25, prow=12, stern=6, wall=13, x0=4, deck=7, band=None):
    """Casco com a proa a leste; z = 0 é a linha d'água."""
    cy = 31
    t = (v.x - x0) / length
    plan = np.where(t < .5, 1 - .42 * np.abs(1 - 2 * np.clip(t, 0, .5)) ** 2.4,
                    np.sqrt(np.clip(1 - (2 * np.clip(t, .5, 1) - 1) ** 2.3, 0, 1)))
    sheer = wall + prow * np.clip(2 * t - 1, 0, 1) ** 2 + stern * np.clip(1 - 2.6 * t, 0, 1) ** 2
    half = beam * plan * (.72 + .28 * np.clip(v.z / wall, 0, 1))
    inside = (t >= 0) & (t <= 1) & (np.abs(v.y - cy) <= half) & (v.z >= 0) & (v.z < sheer)
    plank = -2 * ((v.z % 5) == 4).astype(np.int8)
    v.put(inside, mat, plank)
    v.put(inside & (v.z < 2), "dark")
    v.put(inside & (v.z >= sheer - 2), trim, 1)
    if band:
        v.put(inside & (((v.x - x0) % 19) < 3), band)
    well = (t >= .035) & (t <= .965) & (np.abs(v.y - cy) <= half - 3) & (v.z >= deck)
    v.cut(well & (v.z < 40))
    v.put((t >= .035) & (t <= .965) & (np.abs(v.y - cy) <= half - 2) & (v.z >= deck - 1) & (v.z < deck),
          "pale", -2 * ((v.y % 5) == 0).astype(np.int8))
    return cy


def square_sail(v, x0, x1, y, z0, z1, mats, belly=5, stripe=7):
    u, w = (v.x - x0) / (x1 - x0), (v.z - z0) / (z1 - z0)
    bow = belly * np.sin(np.clip(u, 0, 1) * math.pi) * np.sin(np.clip(w, 0, 1) * math.pi)
    hem = z0 + 3 * np.sin(np.clip(u, 0, 1) * math.pi)
    m = (u >= 0) & (u < 1) & (v.z >= hem) & (w < 1) & (v.y >= y + bow) & (v.y < y + bow + 1.8)
    # Mais claro no alto do bojo, escuro na barra e nas costuras.
    fold = (w > .55).astype(np.int8) - (w < .16) - (np.abs(w - .5) < .015)
    for i, mat in enumerate(mats):
        v.put(m & ((((v.x - x0) // stripe) % len(mats)) == i), mat, fold, 3)
    v.line((x0 - 3, y, z1), (x1 + 3, y, z1), 1.6, "oak")
    v.line((x0, y, z0), (x1, y, z0), .9, "oak")


def boat_porto():
    v = Volume()
    cy = hull(v, "blue", "pale")
    for x in (26, 82):
        v.box(x, x + 5, cy - 20, cy + 20, 10, 12, "oak")
    v.barrel(18, cy, 7, 6, 13)
    v.crate(88, cy - 8, 7, 12, 14, 9)
    v.line((56, cy, 7), (56, cy, 92), 1.9, "oak")
    square_sail(v, 30, 86, cy + 2, 30, 80, ("cream", "red"))
    v.line((56, cy, 90), (112, cy, 22), .6, "rope")
    v.line((56, cy, 90), (6, cy, 18), .6, "rope")
    v.flag(56, cy, 84, 100, 23, 14, "blue", "wheel", "cream")
    v.icon("anchor", 98, 45, 17, "gold")
    return v


def boat_enseada():
    v = Volume()
    cy = hull(v, "clay", "ochre", length=108, beam=23, prow=9, wall=11)
    v.box(30, 35, cy - 18, cy + 18, 9, 11, "oak")
    # Vela latina: verga inclinada e pano triangular.
    v.line((52, cy, 7), (52, cy, 76), 1.8, "oak")
    a, b = (18, 28), (92, 88)
    u = (v.x - a[0]) / (b[0] - a[0])
    top = a[1] + (b[1] - a[1]) * u
    low = a[1] - 3 + 10 * np.clip(u, 0, 1) ** 2
    bow = 5 * np.sin(np.clip(u, 0, 1) * math.pi)
    m = (u >= 0) & (u <= 1) & (v.z <= top) & (v.z >= low) & (v.y >= cy + 1 + bow) & (v.y < cy + 2.9 + bow)
    v.put(m, "orange", (top - v.z < 14).astype(np.int8) - ((np.floor(top - v.z) % 13) == 12) - (v.z < low + 5), 3)
    v.line((14, cy + 2, 25), (96, cy + 2, 91), 1.4, "oak")
    # Rede pendurada na amurada, com boias de cortiça.
    for x in range(50, 88):
        sag = int(9 + 3 * math.sin((x - 50) / 38 * math.pi * 3))
        for z in range(13 - sag, 14):
            if z >= 1 and ((x + z) % 4 == 0 or (x - z) % 4 == 0):
                v.box(x, x + 1, cy + 19, cy + 25, z, z + 1, "net", tone=2)
    for x in range(50, 90, 7):
        v.ball(x, cy + 22, 13, 2.2, 2.2, 2, "cream" if (x // 7) % 2 else "orange", 1)
    mesh = -((v.x + v.y) % 4 == 0).astype(np.int8) - ((v.x - v.y) % 4 == 0)
    v.ball(76, cy - 2, 8, 14, 11, 5, "net", mesh)
    v.ball(70, cy + 2, 9, 8, 7, 5, "net", mesh)
    v.ball(72, cy, 14, 2.4, 2.4, 2, "orange", 1)
    v.ball(82, cy + 3, 13, 2.4, 2.4, 2, "cream", 1)
    return v


def boat_cabo():
    v = Volume()
    cy = hull(v, "dark", "white", length=118, beam=24, prow=32, stern=16, wall=15, band="iron")
    # Peles sobre os bancos.
    for x, m, t in ((24, "fur", 1), (40, "fur", -1), (78, "white", 0), (92, "fur", 0)):
        v.ball(x, cy, 9, 8, 18, 4.5, m, t - ((v.x * 3 + v.y * 5) % 11 < 2).astype(np.int8))
    v.line((60, cy, 7), (60, cy, 84), 2.0, "oak")
    # Vela recolhida na verga.
    for x in range(32, 90):
        v.ball(x, cy + 1, 66 - 2 * abs(math.sin((x - 32) / 10 * math.pi)), 1.4, 4, 4.4, "white",
               -2 if (x - 32) % 10 == 0 else 0)
    v.line((28, cy, 70), (93, cy, 70), 1.5, "oak")
    v.line((60, cy, 82), (116, cy, 44), .6, "rope")
    v.line((60, cy, 82), (8, cy, 30), .6, "rope")
    v.flag(60, cy, 78, 98, 26, 15, "ice", "snow", "blue")
    # Escudos na amurada e lanterna fria na proa.
    for i, x in enumerate((30, 46, 62, 78)):
        d = np.sqrt((v.x - x) ** 2 + (v.z - 13) ** 2)
        s = (v.y >= cy + 20) & (v.y < cy + 26)
        v.put(s & (d <= 6), "blue" if i % 2 else "white")
        v.put(s & (d <= 6) & (d > 4.6), "iron", 1)
        v.put((v.y >= cy + 20) & (v.y < cy + 27) & (d <= 1.6), "gold")
    v.line((118, cy, 40), (118, cy, 58), 1.4, "dark")
    v.line((118, cy, 58), (126, cy, 58), 1.2, "dark")
    v.lantern(126, cy, 45, "ice", 2)
    return v


# --- sinalização -----------------------------------------------------------------

def sign_anchor():
    v = Volume()
    v.box(8, 11, 14, 17, 0, 38, "oak")
    v.box(0, 24, 16, 19, 20, 37, "blue", "z", 6)
    for z in (20, 36):
        v.box(-1, 25, 16, 20, z, z + 2, "pale", tone=1)
    v.icon("anchor", 7, 19, 34, "cream", thick=2)
    v.ball(9, 15, 0, 6, 5, 2.4, "iron")
    return v


def bollard():
    v = Volume()
    v.ball(10, 14, 0, 6, 5, 2, "dark")
    v.barrel(10, 14, 0, 4, 14, "dark", "rope")
    v.ball(10, 14, 14, 5, 5, 2.4, "oak", 1)
    v.put((np.abs(v.z - 8) < 2.5) & (((v.x - 10) ** 2 + (v.y - 14) ** 2) < 26), "rope", -(v.z % 2))
    return v


def buoy():
    v = Volume()
    v.ball(10, 14, 7, 8, 8, 8, "orange")
    v.put((v.mat > 0) & (np.abs(v.z - 7) < 2), "cream")
    v.box(9, 12, 13, 16, 14, 20, "oak")
    for i in range(26):
        a = i / 26 * 2 * math.pi
        v.ball(22 + 7 * math.cos(a), 19 + 5 * math.sin(a), 1, 1.6, 1.6, 1.4, "rope", -(i % 2))
    return v


# --- desenho ---------------------------------------------------------------------

def blur(a, r):
    for axis in range(3):
        a = sum(np.roll(a, i, axis) for i in range(-r, r + 1)) / (2 * r + 1)
    return a


def render(v, base, boat=False):
    """Quadro RGBA com o pivô no meio da borda sul da base."""
    solid = v.mat > 0
    soft = blur(solid.astype(np.float32), 2)
    g = np.stack(np.gradient(-soft))
    g /= np.sqrt((g * g).sum(0)) + 1e-6
    light = np.array([-.18, .42, .89])
    lum = np.tensordot(light, g, 1)
    level = np.clip(np.round(1.0 + lum * 3.4), 0, 5)
    level = np.where(v.flat > 0, v.flat, level) + v.tone
    level = np.clip(level, 0, 5).astype(int)
    w, h = FRAME
    img = np.zeros((h, w, 4), np.uint8)
    part = np.zeros((h, w), int)
    depth = np.full((h, w), -99.0)
    shade = np.zeros((h, w), bool)
    left = PIVOT[0] - base[0] * 16 - OX
    top = PIVOT[1] - base[1] * 32 - OY
    table = np.array([MATS[n] for n in NAMES], np.uint8)
    for z in range(SIZE[2]):
        xs, ys = np.nonzero(solid[:, :, z])
        if not len(xs):
            continue
        sx, sy = xs + left + int(z * .38), ys + top + int(z * .14)
        ok = (sx >= 0) & (sx < w) & (sy >= 0) & (sy < h)
        if z < 34:
            shade[sy[ok], sx[ok]] = True
    for z in range(SIZE[2]):
        xs, ys = np.nonzero(solid[:, :, z])
        px, py = xs + left - int(z * LEAN), ys + top - z
        ok = (px >= 0) & (px < w) & (py >= 0) & (py < h)
        xs, ys, px, py = xs[ok], ys[ok], px[ok], py[ok]
        m = v.mat[xs, ys, z] - 1
        img[py, px, :3] = table[m, level[xs, ys, z]]
        img[py, px, 3] = 255
        part[py, px] = m + 1
        depth[py, px] = z + ys
    # Vinco onde outra peça passa na frente.
    line = np.zeros((h, w), bool)
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        near = np.roll(depth, (dy, dx), (0, 1))
        line |= (part > 0) & (near - depth > 5)
    img[line, :3] = (img[line, :3] * .42 + np.array(OUTLINE[:3]) * .3).astype(np.uint8)
    full = part > 0
    edge = np.zeros_like(full)
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        edge |= np.roll(full, (dy, dx), (0, 1))
    edge &= ~full
    if boat:
        # Reflexo escuro, espuma e a linha d'água no lugar da sombra dura.
        img[shade & ~full] = (10, 34, 58, 84)
        foot = solid[:, :, 0]
        ring = np.zeros((h, w), bool)
        xs, ys = np.nonzero(foot)
        ring[ys + top, xs + left] = True
        wide = ring.copy()
        for dy in range(-3, 4):
            for dx in range(-5, 6):
                if dx * dx / 25 + dy * dy / 9 <= 1:
                    wide |= np.roll(ring, (dy, dx), (0, 1))
        thin = ring.copy()
        for dy, dx in ((0, 2), (0, -2), (1, 0), (-1, 0), (2, 0), (0, 1), (0, -1)):
            thin |= np.roll(ring, (dy, dx), (0, 1))
        yy, xx = np.mgrid[:h, :w]
        img[wide & ~thin & ~full & ((xx // 5 + yy) % 3 > 0)] = (150, 222, 224, 150)
        img[thin & ~full] = (222, 246, 244, 215)
        img[edge & ~wide] = OUTLINE
    else:
        img[shade & ~full] = (20, 15, 36, 78)
        img[edge] = OUTLINE
    return Image.fromarray(img)


CART, BOAT, PROP = (3, 1), (4, 2), (1, 1)
MODELS = [
    ("cart_bastiao", cart_bastiao, CART), ("cart_altarrubra", cart_altarrubra, CART),
    ("cart_porto_bruma", cart_porto, CART), ("cart_solmorto", cart_solmorto, CART),
    ("cart_fortefrio", sled_fortefrio, CART), ("boat_porto_bruma", boat_porto, BOAT),
    ("boat_enseada", boat_enseada, BOAT), ("boat_cabo_gelado", boat_cabo, BOAT),
    ("sign_anchor", sign_anchor, PROP), ("bollard", bollard, PROP), ("buoy", buoy, PROP),
]


def main():
    rows = math.ceil(len(MODELS) / COLS)
    sheet = Image.new("RGBA", (FRAME[0] * COLS, FRAME[1] * rows))
    meta = {"_doc": "Gerado por tools/build_vehicles.py. base em células; art = recorte opaco [x, y, w, h] em relação ao pivô.",
            "frame": FRAME, "pivot": PIVOT, "columns": COLS, "sprites": {}}
    for i, (name, make, base) in enumerate(MODELS):
        img = render(make(), base, name.startswith("boat"))
        sheet.paste(img, (i % COLS * FRAME[0], i // COLS * FRAME[1]))
        box = img.getchannel("A").point(lambda a: 255 if a == 255 else 0).getbbox()
        assert box[0] > 0 and box[1] > 0 and box[2] < FRAME[0] and box[3] < FRAME[1], (name, box)
        meta["sprites"][name] = {"index": i, "base": base,
                                 "art": [box[0] - PIVOT[0], box[1] - PIVOT[1], box[2] - box[0], box[3] - box[1]]}
        print(name, meta["sprites"][name])
    sheet.save(OUT / "vehicles.png")
    (OUT / "vehicles.json").write_text(json.dumps(meta, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
