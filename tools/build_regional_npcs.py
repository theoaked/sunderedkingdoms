"""Trajes e brasões dos NPCs. Regera também a população de build_courts.py.

python -B tools/build_regional_npcs.py [--preview=arquivo.png]
"""
import json
import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

from build_houses import tint
from build_inn_npcs import CHARS, LOOKS, FRONT, BACK, LEFT, RIGHT, INK, GOLD, LIGHT, dye, brim_hat

STYLES = dict(forest="bastiao", plains="altarrubra", desert="solmorto", snow="fortefrio")
ROLES = ("merchant", "villager", "guard", "blacksmith", "healer", "mage_trainer")
FOLK = ("watch", "patrol", "runner", "grower", "baker", "leather")
LINEN, SAND, ICE = "#fff0cd", "#d19e58", "#e2f7fa"


def crest(d, x, y, place, color):
    # Folha, torre, âncora, sol e floco. Matrizes de cinco pixels para os escudos.
    marks = {
        "bastiao": ("   ##", " ### ", "#### ", " ##  ", "#    "),
        "altarrubra": ("# # #", "#####", " ### ", " # # ", "## ##"),
        "porto_bruma": ("  #  ", " ### ", "  #  ", "# # #", " ### "),
        "solmorto": ("  #  ", " # # ", "# # #", " # # ", "  #  "),
        "fortefrio": ("# # #", " ### ", "  #  ", " ### ", "# # #"),
    }
    for j, line in enumerate(marks[place]):
        for i, c in enumerate(line):
            if c == "#":
                d.point((x+i-2, y+j-2), color)


def uniform(d, role, place, colors, row, x, y):
    cloth, jewel, _, metal = colors
    edge = GOLD if role == "watch" else metal
    # A ronda usa faixa cruzada. A sentinela usa ouro.
    k = 1 if row != RIGHT else -1
    if role == "patrol" and row in (BACK, FRONT):
        d.line((x-6,y+10,x+4,y+19), INK, 4)
        d.line((x-6,y+10,x+4,y+19), cloth, 3)
        d.line((x-6,y+9,x+4,y+18), jewel)
    if role == "guard":
        d.line((x,y-1,x,y+2), cloth, 3)
        d.point((x,y), jewel)
    elif place == "bastiao":
        for n in (0, 3):
            d.polygon([(x,y+2),(x+3*k,y-3+n),(x+9*k,y-5+n),(x+6*k,y+n)], cloth, INK)
            d.line((x+k,y+1,x+7*k,y-3+n), jewel)
    elif place == "altarrubra":
        d.polygon([(x-5*k,y+1),(x-3*k,y-5),(x+4*k,y-6),(x+8*k,y-2),
                   (x+7*k,y+4),(x+3*k,y),(x,y+2)], "#bd3542", INK)
        d.line((x-3*k,y-3,x+k,y-5,x+5*k,y-4), jewel)
        d.line((x,y-3,x,y+2), GOLD, 2)
    elif place == "porto_bruma":
        d.polygon([(x-10,y-2),(x-4,y),(x,y-4),(x+4,y),(x+10,y-2),(x+6,y+4),(x-6,y+4)], "#152948", INK)
        d.line((x-8,y-1,x-4,y+1,x,y-3,x+4,y+1,x+8,y-1), jewel)
    elif place == "solmorto":
        d.polygon([(x-5,y+1),(x,y-6),(x+5,y+1)], GOLD, INK)
        d.line((x,y-4,x-2,y), LIGHT)
        d.rounded_rectangle((x-7,y-1,x+7,y+4), 2, LINEN, INK)
        d.line((x-6,y,x+4,y+3), SAND)
        d.line((x-4,y+3,x+6,y), SAND)
    else:
        for h in (-1, 1):
            d.polygon([(x+h*4,y+3),(x+h*8,y+2),(x+h*9,y-5),(x+h*6,y-1),(x+h*3,y)], ICE, INK)
            d.point((x+h*6,y+1), "#8699c4")
        d.line((x,y-1,x,y+3), jewel, 2)
    d.line((x-5,y+3,x+5,y+3), INK, 3)
    d.line((x-5,y+3,x+5,y+3), edge)
    if row in (FRONT, BACK):
        sx, sy = (x+8,y+18) if row == FRONT else (x-8,y+17)
        d.polygon([(sx-5,sy-5),(sx+5,sy-5),(sx+5,sy+2),(sx,sy+7),(sx-5,sy+2)], edge, INK)
        d.polygon([(sx-3,sy-3),(sx+3,sy-3),(sx+3,sy+2),(sx,sy+5),(sx-3,sy+2)], cloth)
        crest(d, sx, sy, place, jewel)


def regional(d, role, place, colors, row, x, y):
    cloth, jewel, hide, _ = colors
    side = {LEFT: -1, RIGHT: 1}.get(row, 0)
    k = -side or 1
    guard = role in ("guard", "watch", "patrol")
    width = 5 if side else 8
    # Colarinhos e mantos deixam visíveis os utensílios de cada ofício.
    neck = y + (10 if role in ("villager", "grower", "healer", "baker") else 9)
    if place == "fortefrio":
        for u in range(-width, width+1):
            top = neck+1-abs(u)//3
            d.line((x+u,top-1,x+u,top+3+(u%2)), INK)
            d.line((x+u,top,x+u,top+2+(u%2)), "#a5b2ce" if u%3 else "#8391aa")
            d.line((x+u,top,x+u,top+1), ICE)
    else:
        points = (x-width,neck,x,neck+3,x+width,neck)
        d.line(points, INK, 5)
        d.line(points, cloth if place != "solmorto" else LINEN, 3)
        d.line((x-width,neck-1,x,neck+2,x+width,neck-1), jewel if place != "solmorto" else SAND)
        if place == "porto_bruma":
            d.line((x-width+1,neck+1,x,neck+4,x+width-1,neck+1), ICE)
    if row == FRONT:
        d.rectangle((x-1,neck+2,x+1,neck+4), jewel, INK)
        d.point((x,neck+2), GOLD)
    # Guarda real com bordado de ouro. O cesto e o martelo distinguem
    # feirantes e ferreiros dos outros moradores de roupa semelhante.
    if role == "watch" and not side:
        for h in (-1, 1):
            d.line((x+h*7,y+9,x+h*4,y+10), GOLD, 2)
            d.point((x+h*6,y+9), LIGHT)
    if role == "grower" and row == FRONT:
        d.arc((x-8,y+12,x+3,y+24), 180, 360, INK, 2)
        for u, col in ((-6,"#e65b4b"),(-3,"#fbcc45"),(0,"#97c94d")):
            d.ellipse((x+u-1,y+16,x+u+2,y+19), col, INK)
        d.polygon([(x-9,y+19),(x+3,y+19),(x+1,y+25),(x-7,y+25)], "#b4763d", INK)
        d.line((x-7,y+20,x+1,y+20), LIGHT)
        for u in (-6,-3,0):
            d.line((x+u,y+22,x+u,y+24), SAND)
    if role == "blacksmith" and row in (FRONT, BACK):
        h = -1 if row == FRONT else 1
        d.line((x+8*h,y+14,x+11*h,y+23), INK, 3)
        d.line((x+8*h,y+14,x+11*h,y+23), "#d28344")
        d.rectangle((x+8*h-4,y+12,x+8*h+4,y+16), "#6a7492", INK)
        d.line((x+8*h-3,y+13,x+8*h+3,y+13), ICE)
    if guard:
        uniform(d, role, place, colors, row, x, max(y, 6))
    elif role in ("mage_trainer", "healer", "baker"):
        # Mantêm capuz ou touca. O broche muda com a região.
        d.line((x-4,y+2,x+4,y+2), cloth, 2)
        d.point([(x-3,y+2),(x+3,y+2),(x,y+3)], jewel)
        if row == BACK:
            crest(d, x, neck+8, place, LIGHT)
    elif role == "blacksmith":
        d.line((x-4,y+2,x+4,y+2), INK, 3)
        d.line((x-4,y+2,x+4,y+2), jewel)
        d.polygon([(x+4*k,y+1),(x+8*k,y+4),(x+7*k,y+7),(x+4*k,y+3)], cloth, INK)
    elif place == "bastiao":
        if role in ("merchant", "grower"):
            brim_hat(d, x, max(5, y-2), hide if role == "merchant" else SAND, jewel, side, cloth)
        else:
            d.polygon([(x-5*k,y+3),(x-3*k,y-1),(x+3*k,y-3),(x+8*k,y),(x+5*k,y+3)], cloth, INK)
            d.line((x-4,y+2,x+4,y+2), jewel)
            d.line((x+3*k,y+1,x+7*k,y-4), "#80b454", 2)
            d.line((x+3*k,y+1,x+8*k,y-5), LIGHT)
    elif place == "altarrubra":
        if role == "grower":
            brim_hat(d,x,max(5,y-2),SAND,cloth,side,GOLD)
        else:
            d.ellipse((x-7,y-4,x+7,y+3), "#bb3945", INK)
            d.line((x-4,y-2,x+2,y-3), "#f47c5c")
            d.line((x-5,y+2,x+5,y+2), GOLD)
            d.line((x+4*k,y+1,x+9*k,y-4), INK, 3)
            d.line((x+4*k,y+1,x+9*k,y-4), LINEN)
    elif place == "porto_bruma":
        if role in ("merchant", "grower"):
            brim_hat(d,x,max(5,y-2),"#df9b2e" if role=="grower" else "#254773",jewel,side)
        else:
            d.pieslice((x-6,y-3,x+6,y+8),180,360,cloth,INK)
            d.line((x-5,y+1,x+5,y+1), ICE, 2)
            d.line((x-4,y+3,x+4,y+3), "#18355d")
            d.ellipse((x-1,y-5,x+1,y-3), "#dc5353", INK)
    elif place == "solmorto":
        if row != FRONT:
            d.polygon([(x+2*k,y+2),(x+5*k,y+2),(x+7*k,y+13),(x+k,y+11)], LINEN, INK)
            d.line((x+4*k,y+3,x+5*k,y+11), SAND)
        d.ellipse((x-7,y-4,x+7,y+4), LINEN, INK)
        d.line((x-6,y-1,x+4,y+3), SAND)
        d.line((x-4,y+3,x+6,y-1), SAND)
        d.line((x-5,y+3,x+5,y+3), cloth)
        if row == FRONT:
            d.rectangle((x-1,y+1,x+1,y+3), jewel, GOLD)
    else:
        d.rounded_rectangle((x-6,y-4,x+6,y+3), 3, hide, INK)
        d.line((x-3,y-2,x+2,y-3), tint(hide, 38))
        d.line((x-6,y+1,x+6,y+1), "#a5b2ce", 3)
        d.line((x-5,y,x+5,y), ICE)
        for u in ((-5,5) if not side else (k,)):
            d.rectangle((x+u-1,y+2,x+u+1,y+7), hide, INK)
            d.line((x+u,y+3,x+u,y+5), "#a5b2ce")


def build(role, place, colors):
    src = CHARS / ("pl_npc_" + role)
    im = Image.open(src.with_suffix(".png")).convert("RGBA")
    size = im.height // 4
    for row in range(4):
        for frame in range(im.width // size):
            box = (frame*size,row*size,(frame+1)*size,(row+1)*size)
            tile = im.crop(box)
            y = tile.getbbox()[1]
            # A lança e o bastão chegam à altura da cabeça.
            x = size // 2
            if role not in ("guard", "mage_trainer"):
                a, _, b, _ = tile.crop((0,y,size,y+5)).getbbox()
                x = (a+b)//2
            if role == "blacksmith":
                dye(tile, (0,y+17,size,y+26), colors[0], 68, only=lambda r,g,b: b>r)
            elif role == "guard":
                dye(tile, (0,y+7,size,y+23), colors[0], 76, only=lambda r,g,b: r>g*1.4)
            elif role == "mage_trainer":
                dye(tile, (x-7,y,x+7,y+23), colors[0], 74, only=lambda r,g,b: b>r)
            elif role == "healer":
                dye(tile, (0,y+12,size,y+25), colors[0], 175)
            else:
                dye(tile, (0,y+8,size,y+24), colors[0], 84 if role=="merchant" else 107)
            regional(ImageDraw.Draw(tile), role, place, colors, row, x, y)
            im.paste(tile, box[:2])
    dst = CHARS / f"pl_npc_{role}_{place}"
    im.save(dst.with_suffix(".png"))
    meta = json.loads(src.with_suffix(".json").read_text())
    meta["layers"][0]["texture"] = f"res://assets/chars/{dst.name}.png"
    dst.with_suffix(".json").write_text(json.dumps(meta,indent="\t")+"\n", encoding="utf8", newline="\n")


def register():
    layout = json.loads((LOOKS.parent / "world_layout.json").read_text(encoding="utf8"))
    homes = {}
    for town in layout["settlements"]:
        place = STYLES[town["biome"]] if town["type"]=="village" else town["id"]
        for npc in layout["npcs"].get(town["id"], []):
            homes[npc["id"]] = place
    homes["farol_cora"] = "porto_bruma"
    raw = LOOKS.read_bytes().decode("utf8")
    for npc, look in json.loads(raw)["npcs"].items():
        layer = look["layers"][0]
        role = next((r for r in ROLES if layer == "pl_npc_"+r or layer.startswith("pl_npc_"+r+"_")), None)
        if not role:
            continue
        # NPCs de campo sem sede usam a região de origem da arte anterior.
        suffix = layer[len("pl_npc_"+role)+1:]
        place = homes.get(npc, STYLES.get(suffix, suffix or "bastiao"))
        target = f"pl_npc_{role}_{place}"
        assert (CHARS / (target+".png")).exists(), target
        raw, count = re.subn(r'("'+re.escape(npc)+r'": \{"native": true, "layers": \[")'+layer+'"',
                             r'\g<1>'+target+'"', raw)
        assert count == 1, npc
    json.loads(raw)
    LOOKS.write_bytes(raw.encode("utf8"))


if __name__ == "__main__":
    from build_courts import PALETTES, costume
    for place, colors in PALETTES.items():
        for role in ROLES:
            build(role, place, colors)
        for role in FOLK:
            costume(role, place, colors)
    register()
    for arg in sys.argv[1:]:
        if arg.startswith("--preview="):
            path = Path(arg.split("=",1)[1])
            path.parent.mkdir(parents=True, exist_ok=True)
            sheet = Image.new("RGBA", (5*88,12*44+18), "#878175")
            labels = ("Bastião", "Altarrubra", "Porto da Bruma", "Solmorto", "Fortefrio")
            for i, place in enumerate(PALETTES):
                d = ImageDraw.Draw(sheet)
                d.rectangle((i*88,0,i*88+87,17),PALETTES[place][0])
                d.text((i*88+44,8),labels[i],font=ImageFont.load_default(),fill=LINEN,anchor="mm")
                for j, role in enumerate(ROLES+FOLK):
                    im = Image.open(CHARS / f"pl_npc_{role}_{place}.png")
                    s = im.height//4
                    for k, row in enumerate((FRONT, BACK)):
                        sheet.alpha_composite(im.crop((0,row*s,s,(row+1)*s)), (i*88+k*44, j*44+18))
            sheet.resize((sheet.width*3,sheet.height*3),Image.NEAREST).save(path)
