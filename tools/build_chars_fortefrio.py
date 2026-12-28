"""Chefes dos finais de Fortefrio, desenhados por código.

    python -B tools/build_chars_fortefrio.py [--preview=<arquivo.png>]

- pl_mob_vigilia_osso: o relógio da enfermaria, de pé em quatro ponteiros.
- pl_mob_batedor_amanha: a armadura de Leif copiada em gelo, com a lasca no
  peito (a partir de pl_npc_guard_fortefrio).
Linhas das folhas: cima, esquerda, baixo, direita. Requer Pillow.
"""
from pathlib import Path
import json
import math
import sys

from PIL import Image

from build_quest_props import COLORS
from voxel_art import Volume, noise, ramp

ROOT = Path(__file__).resolve().parents[1]
CHARS = ROOT / "assets/chars"
INK = (30, 22, 42)


def save(name, frame, foot, anims, note):
    """`anims`: nome -> linhas de quadros."""
    wide = max(len(r) for rows in anims.values() for r in rows)
    sheet = Image.new("RGBA", (wide * frame, sum(len(r) for r in anims.values()) * frame))
    y, where = 0, {}
    for key, rows in anims.items():
        where[key] = [0, y, frame, len(rows[0]), len(rows)]
        for r in rows:
            for i, im in enumerate(r):
                sheet.paste(im, (i * frame, y))
            y += frame
    sheet.save(CHARS / f"{name}.png")
    data = {"foot": foot, "layers": [{"anims": where, "texture": f"res://assets/chars/{name}.png", "z": 0}], "origem": note}
    (CHARS / f"{name}.json").write_text(json.dumps(data, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")
    return sheet


# ------------------------------------------------------------------ relógio

BONE = [(74, 58, 72), (150, 134, 124), (206, 192, 164), (238, 230, 206)]


def clock(swing, facing="s", crack=0):
    r = {k: ramp(c) for k, c in COLORS.items()}
    r["ice"] = ramp("#9fd4ea")
    r["glow"] = r["fire"] = ramp("#86dcf0")
    v = Volume(36, 26, r, INK)
    v.shade = False
    v.box(9, 9, 0, 27, 18, 3, "bark", 0)
    v.box(10, 10, 4, 26, 17, 33, "wood", -1, "z", 4)
    v.box(8, 9, 34, 28, 18, 37, "bark", 1)
    for x in (9, 27):
        v.ball(x, 13, 39, 1.8, 1.8, 2.4, "bone", 1)
    v.ball(18, 13, 39, 5.5, 4, 4.6, "bone", 1, half=True)
    v.front(11, 33, ["....#######....", "..##wwwwwww##..", ".#wwwwwbwwwww#.", ".#wwwwwbwwwww#.", "#wwbbwwbwwbbww#", "#wwbbwwbwwbbww#",
                     "#wwwwwwbbbbwww#", "#wwwwwwwwwwwww#", ".#wwwwwwwwwww#.", ".#wbwbwbwbwbw#.", "..##bwbwbwb##..", "....#######...."],
            {"#": ("bronze", 0), "w": ("bone", 2), "b": ("black", 0)})
    v.front(13, 19, ["ccccccccccc"] * 15, {"c": ("black", -1)})
    for z in range(8, 20):
        v.front_at(18 + round(swing * (19 - z) / 11), z, "gold", 1)
    v.front(17 + swing, 9, [".#.", "###", "###", ".#."], {"#": ("gold", 2)})
    for x in range(9, 28):
        if noise(x) % 3:
            v.front(x, 36, ["#"] * (1 + noise(x, 2) % 5), {"#": ("ice", 2)})
    for i in range(crack):
        v.front_at(11 + noise(i, 9) % 15, 5 + noise(i, 8) % 27, "black", 0)
    im, left, top = v.render(facing, shadow=False)
    return im


def hand(im, x0, y0, x1, y1, tip=True):
    """Ponteiro de osso: haste, nó e ponta de flecha."""
    px = im.load()
    n = max(1, round(math.dist((x0, y0), (x1, y1))))
    dx, dy = (x1 - x0) / n, (y1 - y0) / n

    def dot(x, y, r, tone):
        for j in range(-r, r + 1):
            for i in range(-r, r + 1):
                if i * i + j * j <= r * r + 1:
                    a, b = round(x + i), round(y + j)
                    if 0 <= a < im.width and 0 <= b < im.height:
                        px[a, b] = (*tone, 255)
    for ring, tones in ((1, [INK] * 4), (0, BONE)):
        for i in range(n + 1):
            t = i / n
            wide = 1 if t < .72 else round(3 * (1 - (t - .72) / .28)) if tip else 1
            x, y = x0 + dx * i, y0 + dy * i
            dot(x, y, wide + ring, tones[2] if wide < 2 else tones[3])
            if not ring and wide >= 1:
                dot(x + 1, y + .5, 0, tones[1])


def clock_frame(facing, phase, bob=0, stab=None, fall=0.0):
    f = 96
    im = Image.new("RGBA", (f, f))
    swing = [0, 3, 4, 3, 0, -3, -4, -3, 0][phase % 9]
    body = clock(swing, "n" if facing == "up" else "s", int(fall * 26))
    if fall:
        body = body.rotate(-68 * fall, Image.NEAREST, expand=True)
    cx, base = 48 + round(14 * fall), 70 - bob + round(16 * fall)
    hips = [(-9, -6), (9, -6), (-7, -2), (7, -2)]
    feet = [(-27, 8), (27, 8), (-18, 18), (18, 18)]
    legs = []
    for i, ((hx, hy), (fx, fy)) in enumerate(zip(hips, feet)):
        step = math.sin((phase / 8 + (0 if i in (0, 3) else .5)) * math.tau) if phase or stab is not None else 0
        side = {"left": -1, "right": 1}.get(facing, 0)
        kx, ky = fx + side * step * 6, fy - max(0, step) * 7 + (step * 3 if not side else 0)
        kx, ky = kx * (1 + .28 * fall), ky + (14 - fy * .4) * fall
        legs.append((i, 48 + hx, base + hy, 48 + kx, 72 + ky))
    if stab is not None:
        reach = math.sin(stab * math.pi)
        aim = {"up": (0, -26), "down": (6, 20), "left": (-42, 4), "right": (42, 4)}[facing]
        i = 0 if facing in ("left", "up") else 1
        _, hx, hy, kx, ky = legs[i]
        legs[i] = (i, hx, hy - 8 * reach, kx + (48 + aim[0] - kx) * reach, ky + (72 + aim[1] - ky) * reach - 26 * math.sin(min(1, stab * 2) * math.pi))
    for i, *pts in legs[:2]:
        hand(im, *pts)
    im.alpha_composite(body, (max(0, cx - body.width // 2), max(0, base - body.height)))
    for i, *pts in legs[2:]:
        hand(im, *pts)
    if stab is not None and facing != "up":
        hand(im, *legs[0 if facing == "left" else 1][1:])
    return im


def vigil():
    order = ("up", "left", "down", "right")
    walk = [[clock_frame(d, i, [0, 1, 2, 1, 0, 1, 2, 1, 0][i]) for i in range(9)] for d in order]
    slash = [[clock_frame(d, 0, 0, i / 7) for i in range(8)] for d in order]
    hurt = [[clock_frame("down", 0, 0, None, i / 7) for i in range(8)]]
    return save("pl_mob_vigilia_osso", 96, 45, {"walk": walk, "slash": slash, "hurt": hurt}, "tools/build_chars_fortefrio.py")


# ------------------------------------------------------------------ batedor

ICE = [(18, 30, 62), (36, 72, 122), (70, 128, 178), (124, 186, 218), (186, 228, 242), (240, 252, 255)]


def iced(im):
    out = im.copy()
    px = out.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if not a:
                continue
            t = (r * .35 + g * .45 + b * .2) / 255 * (len(ICE) - 1) * 1.12
            i = min(len(ICE) - 2, int(t))
            k = min(1, t - i)
            c = tuple(round(p + (q - p) * k) for p, q in zip(ICE[i], ICE[i + 1]))
            if noise(x // 3 + y, y // 5) < 16:
                c = ICE[5]
            px[x, y] = (*c, 235)
    return out


def shard(im, cx, cy, up=False):
    if up:
        return
    px = im.load()
    rows = ["..o..", ".oWo.", "oWWVo", ".oVVo", "..Vo.", "..o.."]
    tone = {"o": (92, 40, 128), "W": (255, 214, 250), "V": (222, 110, 226)}
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch in tone and 0 <= cx + i - 2 < im.width:
                px[cx + i - 2, cy + j - 3] = (*tone[ch], 255)


def scout():
    src = Image.open(CHARS / "pl_npc_guard_fortefrio.png").convert("RGBA")
    big = 66

    def grab(col, row):
        f = src.crop((col * 44, row * 44, col * 44 + 44, row * 44 + 44)).resize((big, big), Image.NEAREST)
        f = iced(f)
        shard(f, big // 2 + {1: -3, 3: 3}.get(row, 0), 38, row == 0)
        return f
    walk = [[grab(i, r) for i in range(9)] for r in range(4)]
    push = [(0, -1), (-1, 0), (0, 1), (1, 0)]
    slash = []
    for r in range(4):
        line = []
        for i in range(8):
            reach = [0, -3, -5, 2, 10, 12, 7, 2][i]
            dx, dy = push[r][0] * reach, push[r][1] * reach
            f = Image.new("RGBA", (big, big))
            if i in (4, 5, 6):
                ghost = walk[r][0].copy()
                ghost.putalpha(ghost.getchannel("A").point(lambda a: a // 3))
                f.alpha_composite(ghost)
            pose = walk[r][3 if i in (3, 4, 5) else 0]
            moved = Image.new("RGBA", (big, big))
            moved.paste(pose, (dx, dy))
            f.alpha_composite(moved)
            line.append(f)
        slash.append(line)
    whole = walk[2][0]
    hurt = []
    for i in range(8):
        f = Image.new("RGBA", (big, big))
        t = i / 7
        a, b = whole.load(), f.load()
        for y in range(big):
            for x in range(big):
                if not a[x, y][3]:
                    continue
                piece = (x // 6, y // 6)
                jump = noise(*piece)
                nx = x + round((jump % 17 - 8) * t * 1.6)
                floor = 52 + jump % 6 - (y % 6) // 2
                ny = round(y + (floor - y) * min(1, t * (1.1 + jump % 5 * .1)) ** 2) if y < floor else y
                if 0 <= nx < big and 0 <= ny < big:
                    b[nx, ny] = a[x, y]
        hurt.append(f)
    return save("pl_mob_batedor_amanha", big, 22.5, {"walk": walk, "slash": slash, "hurt": [hurt]}, "tools/build_chars_fortefrio.py")


if __name__ == "__main__":
    sheets = [vigil(), scout()]
    for arg in sys.argv[1:]:
        if arg.startswith("--preview="):
            out = Image.new("RGBA", (max(s.width for s in sheets), sum(s.height for s in sheets)), (104, 118, 140, 255))
            y = 0
            for s in sheets:
                out.alpha_composite(s, (0, y))
                y += s.height
            out.save(arg.split("=", 1)[1])
