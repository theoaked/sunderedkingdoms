"""Desenha acessórios para o corpo plb. python -B tools/build_npc_outfits.py [--check]

Uma linha de quatro direções por traje, separando cabeça e tronco. Não
duplica os quadros do jogador. Mede o movimento nas folhas de cabelo e
cinto para acompanhar o mesmo passo, inclusive nos quadros de ação.
"""
import argparse
import json
from pathlib import Path

from PIL import Image, ImageColor, ImageDraw, ImageOps

ROOT = Path(__file__).resolve().parents[1]
CHARS = ROOT / "assets/chars"
DEST = ROOT / "assets/sprites/npcs"
CELL, COLS = 24, 16
UP, LEFT, DOWN, RIGHT = range(4)
INK, GOLD, LIGHT = "#211c29", "#edb44d", "#fff1ca"


def tint(color, k):
    return tuple(min(255, round(c*k)) for c in ImageColor.getrgb(color))


def head(o, row):
    # Origem local (12,12) no centro do rosto. Perfil desenhado para oeste.
    im = Image.new("RGBA", (CELL, CELL))
    d = ImageDraw.Draw(im)
    side = row in (LEFT, RIGHT)
    front = row == DOWN
    bits, cut, hair = o["details"], o["cut"], o["hair"]
    cloth, edge, hat = o["cloth"], o["edge"], o["hat"]
    x = 12 if row != DOWN else 11

    def box(a, b, w, h, color):
        d.rectangle((x+a, 12+b, x+a+w-1, 11+b+h), color)

    def cap(color, trim):
        box(-5, -5, 11, 4, INK)
        box(-3, -6, 7, 1, INK)
        box(-4, -4, 9, 2, color)
        box(-3, -5, 7, 1, tint(color, 1.23))
        box(-4, -2, 9, 1, trim)
        box(-2, -5, 3, 1, tint(color, 1.46))

    if "skull" not in bits:
        length = 5+cut if o["long"] else 2
        for a in ([4] if side else [-4, 4]):
            box(a, -1, 1, length+1, INK)
            box(a-(1 if a > 0 else -1), -1, 1, length, tint(hair, .83))
            if o["long"]:
                box(a, 1, 1, length-2, hair)
                box(a, length, 1, 1, edge)
        if row == UP and o["long"]:
            box(-3, 2, 7, length-1, tint(hair, .76))
            for i in (-2, 0, 2):
                box(i, 2, 1, length-2, hair)
        if cut in (1, 3):
            box(-2, -4, 5, 2, hair)
            box(-1, -5, 3, 1, tint(hair, .8))
        if cut == 2 and front:
            d.line((12, 9, 8, 12), hair)
        if "beard" in bits and row != UP:
            for i in range(o["beard"]+1):
                k = min(2, i)
                box(-4 if side else k-2, 3+i, 4-k if side else 6-2*k, 1, tint(hair, .71))
                box(-4 if side else 0, 3+i, 1 if side else 2, 1, hair)
        if front:
            box(-2, 1, 1, 1, INK)
            box(2, 1, 1, 1, INK)
    if "crown" in bits:
        box(-5, -3, 12, 2, INK)
        for a, b in ((-5, -6), (0, -8), (5, -6)):
            box(a-1, b, 3, 5, INK)
            box(a, b, 1, 5, GOLD)
            box(a, b, 1, 1, LIGHT)
        box(-5, -4, 12, 1, GOLD)
        box(-4, -3, 10, 1, "#ffd978")
        box(0, -4, 2, 2, edge)
    elif "helmet" in bits:
        cap("#697389", GOLD if o["role"] == "watch" else edge)
        box(-5, -3, 11, 1, cloth)
        box(-1, -6, 2, 4, "#c8d1d8")
        if o["style"] == 2:
            d.line((x-6, 6, x-1, 9, x+2, 9, x+7, 6), edge)
        if o["style"] in (3, 4):
            box(-5, -4, 11, 2, LIGHT if o["style"] == 3 else "#c6cadb")
        if o["role"] != "guard":
            d.line((x, 6, x+5, 2), INK)
            d.line((x+1, 6, x+6, 2), edge)
            d.line((x+2, 6, x+6, 3), cloth)
    elif "toque" in bits:
        cap("#eee1cc", cloth)
        box(-6, -7, 13, 4, INK)
        box(-4, -8, 9, 1, INK)
        box(-5, -6, 11, 3, "#dac7b6")
        box(-4, -7, 9, 3, "#fff3de")
        box(-1, -8, 4, 3, "#fff3de")
        box(-2, -6, 1, 3, "#d1bfae")
    elif "hood" in bits or "skull" in bits:
        for i in range(6):
            box(-6+i, -1-i, 13-i*2, 1, INK)
            box(-5+i, -i, 11-i*2, 1, cloth)
        if not front:
            box(0 if side else -5, -2, 6 if side else 11, 7, tint(cloth, .78))
            d.line((x+4, 11, x+4, 15, x+2, 16), tint(cloth, .58))
            if side:
                box(-5, -1, 4, 2, tint(cloth, .72))
                box(-3, 2, 1, 1, INK)
        for a in ([5] if side else [-6, 5]):
            box(a, -1, 2, 6, tint(cloth, .72))
            box(a, -1, 1, 5, cloth)
        d.line((x-4, 11, x, 7, x+4, 11), edge)
        if "skull" in bits and row != UP:
            box(-4 if side else -3, -1, 4 if side else 7, 4, "#e3d9bc")
            box(-3 if side else -2, 0, 2, 2, INK)
            if front:
                box(2, 0, 2, 2, INK)
                box(0, 2, 1, 1, INK)
                box(-1, 3, 4, 1, "#cfbd99")
    elif "mask" in bits or "ears" in bits:
        for sign in ([1] if side else [-1, 1]):
            for i in range(5):
                a = sign*(3+i)
                box(a, -1-i, 1, 5-i, INK)
                if i < 4:
                    box(a, -1-i, 1, 4-i, o["skin"] if "ears" in bits else LIGHT)
        if "mask" in bits:
            cap("#8a3929", GOLD)
            if row != UP:
                box(-4 if side else -3, -1, 4 if side else 7, 4, "#cc8857")
                box(-4 if side else -2, 0, 3 if side else 5, 1, INK)
                box(-4 if side else 0, -1, 1, 5, LIGHT)
    elif "bandana" in bits:
        box(-4, -3, 9, 2, cloth)
        box(-4, -3, 8, 1, edge)
        d.line((x+4, 10, x+7, 14), cloth)
    elif "brim_hat" in bits:
        color = hat if o["style"] == 4 or o["role"] == "marejada" else ("#e7c88e" if o["style"] == 3 else "#b27a3f")
        cap(color, cloth)
        box(-8, -2, 17, 2, INK)
        box(-7, -2, 15, 1, tint(color, 1.18))
        d.line((x+3, 8, x+6, 5), o["jewel"])
    elif "braid" in bits:
        for i in range(7):
            box(4+i%2, 2+i, 2, 1, tint(hair, .72))
            box(4+i%2, 2+i, 1, 1, hair)
        box(4, 8, 2, 1, edge)
    elif "fringe" in bits and front:
        d.line((13, 9, 10, 12), hair)
    elif "turban" in bits:
        cap(hat, cloth)
        box(-5, -4, 11, 2, hat)
        d.line((x-5, 9, x+2, 6), tint(hat, 1.24))
        box(3, -2, 3, 8, tint(hat, .8))
        box(0, -3, 2, 2, GOLD)
    elif "fur_hat" in bits or "beret" in bits:
        cap(hat, edge)
        box(-6, -5, 4, 3, hat)
        if o["style"] == 4:
            box(-5, -3, 11, 2, "#dedbeb")
        elif o["style"] == 2:
            box(-6, -2, 13, 1, "#263655")
        else:
            d.line((x+3, 8, x+7, 4), INK)
            d.line((x+4, 8, x+7, 5), o["jewel"])
    return ImageOps.mirror(im) if row == RIGHT else im


def torso(o, row):
    im = Image.new("RGBA", (CELL, CELL))
    d = ImageDraw.Draw(im)
    bits, edge, cloth = o["details"], o["edge"], o["cloth"]
    dark = tint(cloth, .65)
    if "fur_collar" in bits:
        edge = "#e4e8f8"
    if row in (LEFT, RIGHT):
        d.line((8, 4, 12, 6, 15, 4), dark, 2)
        d.line((8, 4, 12, 6, 15, 4), edge)
        if "apron" in bits:
            d.rectangle((8, 8, 9, 17), "#f6e3bc" if o["role"] in ("baker","innkeeper") else "#ad6b3c")
        if "cape" in bits:
            d.polygon([(15, 4), (16, 6), (18, 18), (14, 16)], dark, INK)
        if "bag" in bits and row == LEFT:
            d.rectangle((12, 12, 16, 17), "#894932", INK)
            d.line((13, 13, 15, 13), "#c4834a")
            d.point((14, 14), GOLD)
        return ImageOps.mirror(im) if row == RIGHT else im

    if "cape" in bits:
        if row == UP:
            d.polygon([(7, 4), (16, 4), (20, 18), (4, 18)], dark, INK)
            d.line((6, 17, 18, 17), edge)
        else:
            for x, sign in [(4, -1), (19, 1)]:
                d.line((x, 4, x+sign*2, 15), dark, 2)
    if row == UP:
        d.line((6, 4, 11, 6, 17, 4), edge)
        if "apron" in bits:
            d.line((8, 4, 15, 12), "#bc945d")
            d.line((15, 4, 8, 12), "#bc945d")
        if "bag" in bits:
            d.line((16, 4, 7, 13), "#a86a40", 2)
            d.rectangle((4, 12, 8, 16), "#894932", INK)
        return im

    if o["armor"] == "mage_robe":
        d.line((8, 20, 15, 20), o["jewel"])
        if o["role"] in ("mage","healer","crown","tribal","skeleton","nomad"):
            d.line((10, 7, 10, 20), dark)
            d.line((11, 7, 11, 20), tint(o["jewel"], .81))
    collar = "collar" in bits or "fur_collar" in bits
    for x in range(4 if collar else 6, 20 if collar else 18):
        y = 6-int(abs(x-11.5)/2)
        d.point((x, y+1), dark)
        d.point((x, y), edge)
    d.rectangle((11, 5, 12, 6), GOLD)
    d.point((11, 5), LIGHT)
    if "crest" in bits:
        d.rectangle((9, 7, 14, 17), dark)
        d.rectangle((10, 7, 13, 17), cloth)
        d.rectangle((11, 7, 12, 13), edge)
        d.line((10, 9, 13, 9), edge)
        d.line((9, 11, 14, 11), "#825530")
        d.point((12, 11), GOLD)
    if "sash" in bits:
        d.line((7, 6, 13, 12), dark, 2)
        d.line((7, 6, 13, 12), edge)
    if "apron" in bits:
        a = "#f6e3bc" if o["role"] in ("baker", "innkeeper") else "#ad6b3c"
        d.rectangle((8, 7, 15, 16), tint(a, .62))
        d.rectangle((9, 7, 14, 15), a)
        d.rectangle((8, 11, 15, 15), a)
        d.line((9, 11, 14, 11), tint(a, .75))
        d.line((14, 12, 14, 15), tint(a, .85))
        d.line((8, 16, 15, 16), cloth)
        if "fruit" in bits:
            d.rectangle((9, 10, 10, 11), "#ce4e35")
            d.rectangle((12, 10, 13, 11), GOLD)
            d.line((9, 12, 13, 12), "#eed19b")
    if "bag" in bits:
        d.line((6, 4, 16, 13), INK)
        d.line((6, 5, 16, 14), "#bb7a44")
        d.rectangle((14, 11, 19, 16), "#894932", INK)
        d.rectangle((15, 12, 18, 13), "#c4834a")
        d.point((16, 14), GOLD)
    return im


def track():
    """Deslocamento por pose. A cabeça segue o cabelo, o peito segue o cinto."""
    hair, belt = [Image.open(CHARS / f"plb_{part}.png") for part in ("hair", "rope_belt")]
    anims = json.loads((CHARS / "plb_base.json").read_text())["layers"][0]["anims"]
    poses = {}
    for anim, (x, y, size, cols, rows) in anims.items():
        poses[anim] = []
        for row in range(rows):
            frames = []
            for col in range(cols):
                u, v = x+col*size, y+row*size
                rect = (u, v, u+size, v+size)
                h = hair.crop(rect).getbbox()
                b = belt.crop(rect).getbbox()
                hx = (h[0]+h[2])//2 - (31 if row == DOWN or rows == 1 else 32)
                hy = h[1]-14
                if b and anim != "walk":
                    bx, by = (b[0]+b[2])//2-32, (b[1]+b[3])//2-32
                else:
                    bx, by = hx, hy
                frames.append([hx, hy, bx, by])
            poses[anim].append(frames)
    return poses


def build(check):
    data = json.loads((ROOT / "data/npc_outfits.json").read_text(encoding="utf8"))
    outfits = data["outfits"]
    assert set(outfits) == set(data["looks"].values()) | set(data["variants"].values())
    rows = (max(map(int, outfits))+COLS-1)//COLS
    atlas = Image.new("RGBA", (CELL*4*COLS, CELL*2*rows))
    for key, outfit in outfits.items():
        y, x = divmod(int(key)-1, COLS)
        for row in range(4):
            for k, draw in enumerate([head, torso]):
                atlas.paste(draw(outfit, row), ((x*4+row)*CELL, (y*2+k)*CELL))
    path = DEST / "outfits.png"
    motion = DEST / "poses.json"
    poses = json.dumps(track(), separators=(",", ":")) + "\n"
    if check:
        saved = Image.open(path)
        assert saved.size == atlas.size and saved.tobytes() == atlas.tobytes()
        assert motion.read_text() == poses
    else:
        atlas.save(path)
        motion.write_text(poses)
    print(f"{len(outfits)} trajes, {atlas.size}, 4 direções")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    build(parser.parse_args().check)
