"""Volumes em voxels de 1 pixel, desenhados na projeção oblíqua do jogo.

Usado por build_furniture.py. Eixos: x para leste, y para o sul, z para cima.
Um ponto aparece em (x - z/4, y - z): vê-se o topo, a face sul e a face
leste, como nas casas. A luz vem do alto, à esquerda.

Cada voxel guarda (rampa, tom, normal). Sem normal, o tom muda com a face;
com normal, a peça é arredondada. `skin` pinta uma face sem mudar o volume.
"""
from PIL import Image, ImageColor

SHADOW = (24, 12, 26)
TURN = {
    "s": lambda x, y, w, h: (x, y),
    "e": lambda x, y, w, h: (y, w - 1 - x),
    "w": lambda x, y, w, h: (h - 1 - y, x),
    "n": lambda x, y, w, h: (w - 1 - x, h - 1 - y),
}
FACES = {"s": (0, 1), "n": (0, -1), "e": (1, 0), "w": (-1, 0)}


def mix(a, b, t):
    return tuple(round(p + (q - p) * t) for p, q in zip(a, b))


def ramp(color, n=5):
    """Tons de -n a +n: a sombra puxa para o violeta e a luz para o creme."""
    base = ImageColor.getrgb(color)
    out = []
    for i in range(-n, n + 1):
        if i < 0:
            out.append(mix(base, (34, 16, 40), min(0.92, -i * 0.185)))
        else:
            # Primeiro o tom esquenta e só depois clareia.
            warm = tuple(min(255, round(c * (1 + .1 * i) + 5 * i)) for c in base)
            out.append(mix(warm, (255, 240, 196), max(0, i - 1) * 0.13))
    return out


def noise(*k):
    """0..255 estável entre execuções."""
    v = 2166136261
    for n in k:
        v = ((v ^ (int(n) & 0xFFFF)) * 16777619) & 0xFFFFFFFF
        v ^= v >> 13
    return (v ^ (v >> 7)) & 255


# A altura recua um quarto para a esquerda. Os móveis altos vistos de leste
# recuam metade, para a frente deles aparecer.
LEAN = 4


class Volume:
    def __init__(self, w, h, ramps, ink):
        self.w, self.h = w, h
        self.ramps, self.ink = ramps, ink
        self.vox = {}
        self.skin = {}
        self.boards = []
        self.points = {}
        self.flat = None
        self.shade = True

    # ---------------------------------------------------------- volumes

    def put(self, x, y, z, mat, lvl=0, normal=None):
        if z >= 0:
            self.vox[x, y, z] = (mat, lvl, normal)

    def box(self, x0, y0, z0, x1, y1, z1, mat, lvl=0, grain=None, plank=0, seed=0):
        """Limites inclusivos. `grain` é o eixo do veio e `plank` a largura
        das tábuas, medida no eixo atravessado ao veio."""
        x0, y0, z0, x1, y1, z1 = map(round, (x0, y0, z0, x1, y1, z1))
        for x in range(x0, x1 + 1):
            for y in range(y0, y1 + 1):
                for z in range(z0, z1 + 1):
                    t = lvl
                    if grain:
                        if grain == "x":
                            along, lane = x, y + z
                            across = z - z0 if y == y1 or y == y0 else y - y0
                        elif grain == "y":
                            along, lane = y, x + z
                            across = z - z0 if x == x1 or x == x0 else x - x0
                        else:
                            along, lane = z, x + y
                            across = x - x0 if y == y1 or y == y0 else y - y0
                        board = across // plank if plank else 0
                        k = noise(seed, lane, board, (along + 5 * (lane & 3)) // 7)
                        t += -1 if k < 44 else 1 if k > 222 else 0
                        if plank:
                            if across % plank == plank - 1:
                                t = lvl - 3
                            elif across % plank == 0:
                                t = lvl + 1
                    self.vox[x, y, z] = (mat, t, None)

    def cut(self, x0, y0, z0, x1, y1, z1):
        for x in range(x0, x1 + 1):
            for y in range(y0, y1 + 1):
                for z in range(z0, z1 + 1):
                    self.vox.pop((x, y, z), None)

    def cyl(self, cx, cy, z0, z1, r, mat, lvl=0, r1=None, ry=None, bands=None, cap=None):
        """Cilindro ou cone vertical; cx e cy aceitam meio pixel.
        `bands`: {altura: (rampa, tom)}. `cap`: rampa do topo."""
        r1 = r if r1 is None else r1
        z0, z1 = round(z0), round(z1)
        for z in range(z0, z1 + 1):
            t = (z - z0) / max(1, z1 - z0)
            a = r + (r1 - r) * t
            b = a * (ry / r if ry else 1)
            m, l = (bands or {}).get(z, (mat, lvl))
            for x in range(int(cx - a) - 1, int(cx + a) + 2):
                for y in range(int(cy - b) - 1, int(cy + b) + 2):
                    u, v = (x - cx) / (a + .01), (y - cy) / (b + .01)
                    if u * u + v * v <= 1.0:
                        if z == z1:
                            self.vox[x, y, z] = (cap or m, l if cap is None else 0, None)
                        else:
                            self.vox[x, y, z] = (m, l, (u, v, 0.0))

    def ball(self, cx, cy, cz, rx, ry, rz, mat, lvl=0, half=False):
        for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
            for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
                for z in range(max(0, int(cz - rz) - 1), int(cz + rz) + 2):
                    if half and z < cz:
                        continue
                    a, b, c = (x - cx) / rx, (y - cy) / ry, (z - cz) / rz
                    if a * a + b * b + c * c <= 1.0:
                        self.vox[x, y, z] = (mat, lvl, (a, b, c))

    def roll(self, x0, x1, cy, cz, ry, rz, mat, lvl=0, grain=False, plank=0, half=False):
        """Cilindro deitado no eixo x (troncos e tampas abauladas)."""
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for z in range(max(0, int(cz - rz) - 1), int(cz + rz) + 2):
                if half and z < cz:
                    continue
                b, c = (y - cy) / ry, (z - cz) / rz
                if b * b + c * c > 1.0:
                    continue
                for x in range(x0, x1 + 1):
                    t = lvl
                    if grain:
                        k = noise(y * 3 + z, (x + z * 3) // 6)
                        t += -1 if k < 50 else 1 if k > 225 else 0
                    if plank and (y + z) % plank == 0:
                        t -= 2
                    self.vox[x, y, z] = (mat, t, (0.0, b, c))

    def roll_y(self, cx, y0, y1, cz, rx, rz, mat, lvl=0, grain=False, half=False):
        for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
            for z in range(max(0, int(cz - rz) - 1), int(cz + rz) + 2):
                if half and z < cz:
                    continue
                a, c = (x - cx) / rx, (z - cz) / rz
                if a * a + c * c > 1.0:
                    continue
                for y in range(y0, y1 + 1):
                    t = lvl
                    if grain:
                        k = noise(x * 3 + z, (y + z * 3) // 6)
                        t += -1 if k < 50 else 1 if k > 225 else 0
                    self.vox[x, y, z] = (mat, t, (a, 0.0, c))

    # ---------------------------------------------------------- pintura

    def front(self, x0, z1, rows, key, face="s"):
        """Desenho em caracteres sobre a frente (ou os fundos, com "n").
        z1 é a linha de cima. Espaço não pinta; `key`: letra -> (rampa, tom)."""
        ys = range(self.h - 1, -1, -1) if face == "s" else range(self.h)
        for j, row in enumerate(rows):
            for i, ch in enumerate(row):
                if ch == " " or ch == ".":
                    continue
                x, z = x0 + i, z1 - j
                for y in ys:
                    if (x, y, z) in self.vox:
                        self.skin[x, y, z, face] = key[ch]
                        break

    def front_at(self, x, z, mat, lvl=0, face="s"):
        self.front(x, z, ["#"], {"#": (mat, lvl)}, face)

    def side(self, y0, z1, rows, key):
        """O mesmo nas duas laterais (leste e oeste)."""
        for face, xs in (("e", range(self.w - 1, -1, -1)), ("w", range(self.w))):
            for j, row in enumerate(rows):
                for i, ch in enumerate(row):
                    if ch in " .":
                        continue
                    y, z = y0 + i, z1 - j
                    for x in xs:
                        if (x, y, z) in self.vox:
                            self.skin[x, y, z, face] = key[ch]
                            break

    def top(self, x0, y0, rows, key):
        for j, row in enumerate(rows):
            for i, ch in enumerate(row):
                if ch != " " and ch != ".":
                    self.top_at(x0 + i, y0 + j, *key[ch])

    def top_at(self, x, y, mat, lvl=0):
        for z in range(63, -1, -1):
            if (x, y, z) in self.vox:
                self.skin[x, y, z, "t"] = (mat, lvl)
                return

    def tint(self, x, y, z, lvl):
        if (x, y, z) in self.vox:
            m, l, n = self.vox[x, y, z]
            self.vox[x, y, z] = (m, l + lvl, n)

    def board(self, x, y, z, image, front=0, faces="sewn"):
        """Imagem de frente para a câmera, apoiada pelo meio da base."""
        self.boards.append((x, y, z, image, front, faces))

    def point(self, name, x, y, z):
        self.points[name] = (x, y, z)

    # ---------------------------------------------------------- desenho

    def project(self, p, facing, lean=LEAN):
        x, y = TURN[facing](p[0], p[1], self.w, self.h)
        return x - p[2] / lean, y - p[2]

    def render(self, facing="s", shadow=True, outline=True, lean=LEAN):
        """Devolve (imagem recortada, x, y) em relação ao canto noroeste."""
        def lift(z):
            return z // lean

        turn = TURN[facing]
        w, h = self.w, self.h
        vox = {}
        for (x, y, z), v in self.vox.items():
            a, b = turn(x, y, w, h)
            vox[a, b, z] = v
        names = {"t": "t"}
        for f, (dx, dy) in FACES.items():
            a0, b0 = turn(0, 0, w, h)
            a1, b1 = turn(dx, dy, w, h)
            names[f] = next(g for g, d in FACES.items() if d == (a1 - a0, b1 - b0))
        skin = {}
        for (x, y, z, f), v in self.skin.items():
            a, b = turn(x, y, w, h)
            skin[a, b, z, names[f]] = v

        buf = {}
        for (x, y, z) in vox:
            open_t = (x, y, z + 1) not in vox
            open_s = (x, y + 1, z) not in vox
            open_e = (x + 1, y, z) not in vox
            if not (open_t or open_s or open_e):
                continue
            if open_t or open_s or open_e:
                f = "t" if open_t else "s" if open_s else "e"
                p = (x - lift(z + 1), y - z - 1)
                if p not in buf or buf[p][0] < 2 * z + 1:
                    buf[p] = (2 * z + 1, x, y, z, f)
                f = "s" if open_s else "e" if open_e else "t"
                p = (x - lift(z), y - z)
                if p not in buf or buf[p][0] < 2 * z:
                    buf[p] = (2 * z, x, y, z, f)

        px = {}
        for p, (d, x, y, z, f) in buf.items():
            mat, lvl, n = vox[x, y, z]
            painted = skin.get((x, y, z, f))
            if painted:
                mat, lvl = painted
            table = self.ramps[mat]
            if mat in ("fire", "glow"):
                px[p] = table[max(0, min(10, 5 + lvl))]
                continue
            if n and not painted:
                nx, ny = n[0], n[1]
                if facing != "s":
                    a0, b0 = turn(0, 0, w, h)
                    a1, b1 = turn(100, 0, w, h)
                    a2, b2 = turn(0, 100, w, h)
                    nx, ny = ((a1 - a0) * n[0] + (a2 - a0) * n[1]) / 100, ((b1 - b0) * n[0] + (b2 - b0) * n[1]) / 100
                lvl += round(-2.1 * nx - 0.5 * ny + 1.9 * n[2] - 0.35)
            else:
                lvl += {"t": 1, "s": 0, "e": -2}[f]
            if f == "t" and not n:
                if (x, y + 1, z) not in vox:
                    lvl += 1
                # Sombra curta ao lado de uma parte mais alta.
                if (x - 1, y, z + 1) in vox or (x, y - 1, z + 1) in vox or (x - 2, y, z + 2) in vox:
                    lvl -= 2
            elif f == "s" and ((x, y + 1, z + 1) in vox or (x, y + 2, z + 2) in vox or (x, y + 1, z + 2) in vox):
                lvl -= 2
            elif f == "e" and (x + 1, y, z + 1) in vox:
                lvl -= 1
            px[p] = table[max(0, min(10, 5 + lvl))]

        # Furos de 1 pixel que a inclinação abre nas peças arredondadas.
        for p, (d, x, y, z, f) in list(buf.items()):
            a, b = buf.get((p[0] - 1, p[1])), buf.get((p[0] + 1, p[1]))
            if a and b and min(a[0], b[0]) - d > 3 and vox[a[1:4]][2] and vox[b[1:4]][2]:
                buf[p], px[p] = a, px[p[0] - 1, p[1]]

        # Um degrau de profundidade vira contorno interno no lado de trás.
        for p, (d, x, y, z, f) in list(buf.items()):
            for q in ((p[0] + 1, p[1]), (p[0] - 1, p[1]), (p[0], p[1] + 1), (p[0], p[1] - 1)):
                o = buf.get(q)
                if o and o[0] - d > 5 and vox[x, y, z][0] not in ("fire", "glow"):
                    px[p] = mix(px[p], self.ink, 0.62)
                    break

        depth = {p: b[0] for p, b in buf.items()}
        for bx, by, bz, image, ahead, faces in self.boards:
            if facing not in faces:
                continue
            a, b = turn(bx, by, w, h)
            x0 = a - lift(bz) - image.width // 2
            y0 = b - bz - image.height + 1
            data = image.load()
            for j in range(image.height):
                z = bz + image.height - 1 - j
                for i in range(image.width):
                    c = data[i, j]
                    if c[3]:
                        p = (x0 + i, y0 + j)
                        if depth.get(p, -1) <= 2 * (z + ahead) + 1:
                            px[p] = c[:3] if c[3] == 255 else mix(px.get(p, c[:3]), c[:3], c[3] / 255)
                            depth[p] = 2 * z + 1

        out = {p: (*c, 255) for p, c in px.items()}
        if outline:
            for (x, y) in list(px):
                for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if q not in px:
                        out[q] = (*self.ink, 255)
        if shadow and self.shade:
            tall = {}
            for (x, y, z) in vox:
                tall[x, y] = max(tall.get((x, y), 0), z)
            for (x, y), z in tall.items():
                reach = min(7, 2 + z // 4)
                for t in range(reach):
                    q = (x + t, y + t // 2 + 1)
                    if q not in out:
                        out[q] = (*SHADOW, 104 if t < reach - 2 else 58)
        x0 = min(p[0] for p in out)
        y0 = min(p[1] for p in out)
        x1 = max(p[0] for p in out)
        y1 = max(p[1] for p in out)
        im = Image.new("RGBA", (x1 - x0 + 1, y1 - y0 + 1))
        data = im.load()
        for (x, y), c in out.items():
            data[x - x0, y - y0] = c
        return im, x0, y0
