"""Estalajadeiros, viajantes e carpinteiros das cinco capitais.

    python -B tools/build_inn_npcs.py [--preview=<arquivo.png>]

Roupas e acessórios sobre as sheets base pl_npc_*, como em build_courts.py.
As bases não mudam. Também registra os 15 NPCs em data/appearance.json.
Requer Pillow.
"""
from pathlib import Path
import json
import sys

from PIL import Image, ImageDraw

from build_houses import tint

ROOT = Path(__file__).resolve().parents[1]
CHARS = ROOT / "assets/chars"
LOOKS = ROOT / "data/appearance.json"
INK, GOLD, LIGHT, STEEL = "#291e31", "#dda044", "#fff0ab", "#b9c6d2"
BACK, LEFT, FRONT, RIGHT = range(4)
# Tecido, detalhe, couro e chapéu de cada cidade.
CITIES = {
    "bastiao": ("#3b7046", "#a8d264", "#7c4a2c", "#2f5637"),
    "altarrubra": ("#a23a3e", "#f2c545", "#8a5630", "#e3b65c"),
    "porto_bruma": ("#2a5f92", "#63ddcc", "#6a5148", "#22406b"),
    "solmorto": ("#1f8a84", "#ffcb52", "#a35a2c", "#f1dfb8"),
    "fortefrio": ("#4a5d92", "#8beaff", "#5a4038", "#e8e4da"),
}
KEEPER_BASE = {"bastiao": "merchant", "altarrubra": "villager", "porto_bruma": "merchant", "solmorto": "villager", "fortefrio": "merchant"}
SKIN = {"solmorto": (.80, .74, .70)}


def is_skin(r, g, b):
    return r > 120 and g > 70 and r > g * 1.15 and g > b * 1.05 and r - b < 135


def dye(tile, box, color, light=110, keep_skin=True, only=None):
    """Troca a cor do tecido dentro do recorte, conservando luz e contorno."""
    x0, y0, x1, y1 = box
    for y in range(max(0, y0), min(tile.height, y1 + 1)):
        for x in range(max(0, x0), min(tile.width, x1 + 1)):
            r, g, b, a = tile.getpixel((x, y))
            if not a or max(r, g, b) < 46 or (keep_skin and is_skin(r, g, b)):
                continue
            if only and not only(r, g, b):
                continue
            tile.putpixel((x, y), (*tint(color, max(-70, min(70, (r + g + b) // 3 - light))), a))


def tan(tile, factor):
    for y in range(tile.height):
        for x in range(tile.width):
            r, g, b, a = tile.getpixel((x, y))
            if a and is_skin(r, g, b):
                tile.putpixel((x, y), (*(round(c * f) for c, f in zip((r, g, b), factor)), a))


def keeper(d, tile, place, row, x, y):
    cloth, jewel, hide, hat = CITIES[place]
    if KEEPER_BASE[place] == "merchant":
        dye(tile, (0, y + 8, tile.width, y + 22), cloth, 78)
    else:
        dye(tile, (0, y + 7, tile.width, y + 16), cloth, 118)
        dye(tile, (0, y + 17, tile.width, y + 29), hide, 100)
    side = {LEFT: -1, RIGHT: 1}.get(row, 0)
    linen, shade = "#f6ecd2", "#cdbb98"
    if row == FRONT:
        # Avental de peitilho, com bolso e pano no ombro.
        d.polygon([(x - 3, y + 11), (x + 3, y + 11), (x + 5, y + 16), (x + 5, y + 25), (x - 5, y + 25), (x - 5, y + 16)], linen, INK)
        d.line((x - 4, y + 16, x + 4, y + 16), shade)
        d.rectangle((x - 2, y + 19, x + 2, y + 21), shade)
        d.line((x - 3, y + 24, x + 3, y + 24), jewel if place != "bastiao" else cloth)
        d.line((x + 5, y + 10, x + 7, y + 15), INK, 3)
        d.line((x + 5, y + 10, x + 7, y + 15), "#ffffff")
        d.ellipse((x - 9, y + 17, x - 5, y + 21), None, GOLD)
        d.line((x - 7, y + 21, x - 7, y + 24), GOLD)
        d.point((x - 6, y + 24), LIGHT)
    elif row == BACK:
        d.line((x - 5, y + 16, x + 5, y + 16), linen)
        d.polygon([(x - 1, y + 16), (x - 3, y + 20), (x, y + 18), (x + 3, y + 20), (x + 1, y + 16)], linen, INK)
    else:
        d.polygon([(x + side, y + 12), (x + 4 * side, y + 13), (x + 5 * side, y + 24), (x + side, y + 24)], linen, INK)
        d.line((x - 3 * side, y + 16, x + 3 * side, y + 16), shade)
    if place == "bastiao":
        d.pieslice((x - 5, y - 2, x + 5, y + 7), 180, 360, hat, INK)
        d.line((x - 5, y + 2, x + 5, y + 2), jewel)
    elif place == "porto_bruma":
        # Gorro de marinheiro.
        d.pieslice((x - 5, y - 3, x + 5, y + 8), 180, 360, hat, INK)
        d.line((x - 5, y + 2, x + 5, y + 2), "#eef0e6")
        d.ellipse((x - 1, y - 5, x + 1, y - 3), "#c8503f", INK)
    elif place == "altarrubra":
        d.line((x - 4, y + 2, x + 4, y + 2), "#c23a3c", 2)
        d.point([(x - 2, y + 2), (x + 1, y + 2)], "#fff2d0")
    elif place == "solmorto":
        d.pieslice((x - 5, y - 2, x + 5, y + 8), 180, 360, "#c23a56", INK)
        d.line((x - 5, y + 2, x + 5, y + 2), GOLD)
        if row == FRONT:
            d.point((x, y + 2), "#37c9b6")
    else:
        d.pieslice((x - 5, y - 2, x + 5, y + 8), 180, 360, hide, INK)
        d.line((x - 5, y + 2, x + 5, y + 2), hat, 2)


def brim_hat(d, x, y, col, band, side, feather=None):
    d.ellipse((x - 9, y, x + 9, y + 5), INK)
    d.ellipse((x - 8, y, x + 8, y + 4), tint(col, -16))
    d.line((x - 6, y + 1, x + 4, y + 1), tint(col, 26))
    d.pieslice((x - 5, y - 5, x + 5, y + 6), 180, 360, col, INK)
    d.line((x - 3, y - 3, x, y - 4), tint(col, 34))
    d.line((x - 4, y, x + 4, y), band)
    if feather:
        k = -1 if side >= 0 else 1
        d.line((x + 3 * k, y - 1, x + 7 * k, y - 4), INK, 3)
        d.line((x + 3 * k, y - 1, x + 7 * k, y - 4), feather)


def pack(d, x0, y0, x1, y1, hide, cloth, roll=True):
    if roll:
        d.rounded_rectangle((x0 - 1, y0 - 4, x1 + 1, y0 + 1), 2, cloth, INK)
        d.line((x0 + 1, y0 - 3, x1 - 1, y0 - 3), tint(cloth, 38))
    d.rounded_rectangle((x0, y0, x1, y1), 2, hide, INK)
    d.line((x0 + 1, y0 + 1, x1 - 1, y0 + 1), tint(hide, 40))
    mid = (y0 + y1) // 2
    d.line((x0 + 1, mid, x1 - 1, mid), tint(hide, -34))
    if x1 - x0 > 7:
        d.rectangle((x0 + 2, mid + 1, x1 - 2, y1 - 2), tint(hide, 14), tint(hide, -44))
        for u in (x0 + 3, x1 - 3):
            d.line((u, y0 + 1, u, mid + 2), tint(hide, -44))
            d.point((u, mid), GOLD)


def trader_under(d, tile, place, row, x, y):
    """Capa e mochila que ficam atrás do corpo."""
    cloth, _, hide, _ = CITIES[place]
    cape = CAPES[place]
    if row == FRONT:
        # A mochila cheia aparece dos dois lados e acima dos ombros.
        pack(d, x - 9, y + 6, x + 9, y + 18, hide, cloth)
        d.polygon([(x - 6, y + 9), (x + 6, y + 9), (x + 11, y + 26), (x - 11, y + 26)], cape, INK)
        d.line((x - 9, y + 24, x - 6, y + 12), tint(cape, 26))


CAPES = {"bastiao": "#4d5d34", "altarrubra": "#8d5a35", "porto_bruma": "#d9a63a", "solmorto": "#d9b87e", "fortefrio": "#6b5a5c"}


def trader(d, tile, place, row, x, y):
    cloth, jewel, hide, hat = CITIES[place]
    cape = CAPES[place]
    side = {LEFT: -1, RIGHT: 1}.get(row, 0)
    if row == BACK:
        d.polygon([(x - 6, y + 8), (x + 6, y + 8), (x + 10, y + 26), (x + 4, y + 27), (x, y + 26), (x - 5, y + 27), (x - 10, y + 26)], cape, INK)
        for u in (-6, -1, 5):
            d.line((x + u // 2, y + 20, x + u, y + 25), tint(cape, -26))
        pack(d, x - 7, y + 9, x + 7, y + 21, hide, cloth)
        # Caneca, corda e lanterna penduradas.
        d.rectangle((x + 8, y + 16, x + 10, y + 19), STEEL, INK)
        d.ellipse((x - 11, y + 15, x - 7, y + 20), None, "#d3b57c")
    elif row == FRONT:
        d.polygon([(x - 7, y + 9), (x - 3, y + 10), (x - 5, y + 25), (x - 10, y + 25)], cape, INK)
        d.polygon([(x + 7, y + 9), (x + 3, y + 10), (x + 5, y + 25), (x + 10, y + 25)], tint(cape, -14), INK)
        d.line((x - 8, y + 22, x - 6, y + 11), tint(cape, 26))
        d.line((x - 3, y + 10, x - 3, y + 17), hide, 2)
        d.line((x + 3, y + 10, x + 3, y + 17), hide, 2)
        d.polygon([(x - 6, y + 8), (x, y + 11), (x + 6, y + 8), (x + 5, y + 11), (x, y + 13), (x - 5, y + 11)], tint(cape, 18), INK)
        d.rectangle((x - 1, y + 11, x + 1, y + 13), GOLD, INK)
        d.rectangle((x - 5, y + 18, x + 5, y + 19), hide)
        d.rectangle((x + 3, y + 18, x + 7, y + 23), tint(hide, 24), INK)
        d.point((x + 5, y + 20), GOLD)
    else:
        b = -side
        d.polygon([(x - 1 * side, y + 8), (x + 5 * b, y + 10), (x + 8 * b, y + 26), (x + 1 * b, y + 26)], cape, INK)
        d.line((x + 4 * b, y + 14, x + 6 * b, y + 24), tint(cape, 24))
        pack(d, min(x + 3 * b, x + 10 * b), y + 9, max(x + 3 * b, x + 10 * b), y + 21, hide, cloth)
        d.line((x, y + 9, x + 3 * b, y + 16), hide, 2)
        d.rectangle((x + 6 * b - 1, y + 21, x + 6 * b + 1, y + 24), STEEL, INK)
    if place == "solmorto":
        # Turbante com ponta solta sobre a nuca.
        if row != FRONT:
            b = -side if side else 0
            d.polygon([(x + 3 * b - 2, y + 3), (x + 3 * b + 3, y + 3), (x + 4 * b + 3, y + 11), (x + 4 * b - 2, y + 12)], hat, INK)
        y -= 1
        d.ellipse((x - 6, y - 5, x + 6, y + 4), hat, INK)
        d.line((x - 5, y, x + 3, y - 3), tint(hat, -45))
        d.line((x - 3, y + 2, x + 5, y - 1), tint(hat, -45))
        d.line((x - 5, y + 3, x + 5, y + 3), cloth)
        if row == FRONT:
            d.point((x, y + 2), jewel)
            d.point((x, y + 1), LIGHT)
    elif place == "fortefrio":
        # Gorro de pele com abas.
        d.rounded_rectangle((x - 6, y - 4, x + 6, y + 3), 3, hide, INK)
        for u in range(-6, 7):
            d.line((x + u, y + 1 + (u % 2), x + u, y + 3), hat if u % 3 else "#c9c2b8")
        for u in ((-6, 6) if not side else (-1 * side,)):
            d.rectangle((x + u - 1, y + 3, x + u + 1, y + 8), hat, INK)
        d.line((x - 3, y - 2, x + 1, y - 3), tint(hide, 34))
    elif place == "porto_bruma":
        # Chapéu de chuva de marinheiro, aba caída atrás.
        y -= 2
        d.ellipse((x - 9, y, x + 9, y + 5), INK)
        d.ellipse((x - 8, y, x + 8, y + 4), "#c98f2c")
        d.pieslice((x - 6, y - 5, x + 6, y + 6), 180, 360, "#e7b846", INK)
        d.line((x - 3, y - 3, x + 1, y - 4), "#fff0b0")
        d.line((x - 5, y, x + 5, y), hat)
    else:
        brim_hat(d, x, y - 2, hat if place == "altarrubra" else "#6b4a2c", cloth if place == "altarrubra" else jewel, side,
                 "#c23a3c" if place == "altarrubra" else "#e9f2c8")


def carpenter(d, tile, place, row, x, y):
    cloth, jewel, hide, hat = CITIES[place]
    side = {LEFT: -1, RIGHT: 1}.get(row, 0)
    dye(tile, (0, y + 17, tile.width, y + 27), hide if place != "fortefrio" else "#6e6a78", 62, only=lambda r, g, b: b > r)
    wood = "#d9a45c"
    if row == FRONT:
        # Camisa de manga curta, avental de couro claro, régua e formão.
        d.polygon([(x - 7, y + 9), (x - 3, y + 8), (x, y + 10), (x + 3, y + 8), (x + 7, y + 9), (x + 7, y + 13), (x + 5, y + 14), (x + 5, y + 19), (x - 5, y + 19), (x - 5, y + 14), (x - 7, y + 13)], cloth, INK)
        d.line((x - 6, y + 10, x - 4, y + 9), tint(cloth, 34))
        d.polygon([(x - 3, y + 11), (x + 3, y + 11), (x + 5, y + 17), (x + 5, y + 24), (x - 5, y + 24), (x - 5, y + 17)], "#c58a4e", INK)
        d.line((x - 4, y + 17, x + 4, y + 17), "#8a5630")
        d.line((x - 2, y + 12, x - 2, y + 16), "#f0c088")
        d.rectangle((x - 3, y + 19, x + 3, y + 22), "#a86f3a", "#7a4a28")
        d.line((x - 2, y + 15, x - 2, y + 19), LIGHT)
        d.line((x + 1, y + 16, x + 1, y + 19), STEEL)
        d.point((x + 1, y + 15), "#b53a38")
    elif row == BACK:
        d.polygon([(x - 7, y + 9), (x + 7, y + 9), (x + 6, y + 18), (x - 6, y + 18)], cloth, INK)
        d.line((x - 4, y + 9, x + 4, y + 17), "#8a5630", 2)
        d.line((x + 4, y + 9, x - 4, y + 17), "#8a5630", 2)
        # Serrote preso às costas.
        d.polygon([(x - 8, y + 20), (x + 5, y + 7), (x + 8, y + 9), (x - 6, y + 23)], STEEL, INK)
        for i in range(6):
            d.point((x - 5 + i * 2, y + 22 - i * 2), INK)
        d.line((x - 6, y + 20, x + 5, y + 9), "#eef6fb")
        d.rectangle((x + 4, y + 4, x + 9, y + 9), wood, INK)
        d.point([(x + 6, y + 6), (x + 7, y + 7)], INK)
    else:
        b = -side
        d.polygon([(x - 3, y + 9), (x + 3, y + 9), (x + 3, y + 18), (x - 3, y + 18)], cloth, INK)
        d.polygon([(x + 1 * side, y + 11), (x + 4 * side, y + 12), (x + 4 * side, y + 24), (x + 1 * side, y + 24)], "#c58a4e", INK)
        d.line((x + 5 * b, y + 8, x + 5 * b, y + 21), INK, 4)
        d.line((x + 5 * b, y + 8, x + 5 * b, y + 20), STEEL, 2)
        d.rectangle((x + 5 * b - 2, y + 4, x + 5 * b + 2, y + 8), wood, INK)
    # Lenço da cidade e lápis na orelha.
    d.pieslice((x - 5, y - 2, x + 5, y + 7), 180, 360, cloth, INK)
    d.line((x - 4, y + 2, x + 4, y + 2), jewel)
    if row == BACK or side:
        b = -side
        d.polygon([(x + 4 * b, y + 2), (x + 8 * b if side else x - 3, y + 6), (x + 4 * b + (0 if side else 3), y + 6)], cloth, INK)
    if row in (FRONT, side and row):
        k = side or 1
        d.line((x + 4 * k, y + 2, x + 6 * k, y - 1), "#f2c545")
    if place == "fortefrio":
        d.line((x - 6, y + 9, x + 6, y + 9), INK, 3)
        d.line((x - 6, y + 9, x + 6, y + 9), "#e8e4da", 2)


ROLES = {"innkeeper": keeper, "traveler": trader, "carpenter": carpenter}
NPCS = {"innkeeper": "inn_keeper_{}", "traveler": "inn_trader_{}", "carpenter": "market_carpintaria_{}"}


def build(role, place):
    base = {"innkeeper": KEEPER_BASE[place], "traveler": "merchant", "carpenter": "blacksmith"}[role]
    im = Image.open(CHARS / f"pl_npc_{base}.png").convert("RGBA")
    size = im.height // 4
    out = Image.new("RGBA", im.size)
    for row in range(4):
        for frame in range(im.width // size):
            box = (frame * size, row * size, (frame + 1) * size, (row + 1) * size)
            tile = im.crop(box)
            bounds = tile.getbbox()
            if not bounds:
                continue
            y = bounds[1]
            a, _, b, _ = tile.crop((0, y, size, y + 5)).getbbox()
            x = (a + b) // 2
            if place in SKIN:
                tan(tile, SKIN[place])
            if role == "traveler":
                dye(tile, (0, y + 8, size, y + 22), CITIES[place][0], 78)
                under = Image.new("RGBA", tile.size)
                trader_under(ImageDraw.Draw(under), under, place, row, x, y)
                under.alpha_composite(tile)
                tile = under
            ROLES[role](ImageDraw.Draw(tile), tile, place, row, x, y)
            out.paste(tile, box[:2])
    dst = CHARS / f"pl_npc_{role}_{place}"
    out.save(dst.with_suffix(".png"))
    meta = json.loads((CHARS / f"pl_npc_{base}.json").read_text(encoding="utf-8"))
    meta["layers"][0]["texture"] = f"res://assets/chars/{dst.name}.png"
    dst.with_suffix(".json").write_text(json.dumps(meta, indent="\t") + "\n", encoding="utf-8", newline="\n")
    return out


def register():
    """Acrescenta as entradas no começo de `npcs`, sem reformatar o resto."""
    raw = LOOKS.read_bytes().decode("utf-8")
    end = "\r\n" if "\r\n" in raw else "\n"
    known = json.loads(raw)["npcs"]
    lines = []
    for role, pattern in NPCS.items():
        for place in CITIES:
            npc = pattern.format(place)
            if npc not in known:
                lines.append(f'\t\t"{npc}": {{"native": true, "layers": ["pl_npc_{role}_{place}"]}},')
    if lines:
        mark = f'\t"npcs": {{{end}'
        if raw.count(mark) != 1:
            raise ValueError("Bloco npcs não encontrado em appearance.json")
        raw = raw.replace(mark, mark + end.join(lines) + end)
        json.loads(raw)
        LOOKS.write_bytes(raw.encode("utf-8"))
    print(f"{len(lines)} NPCs novos em appearance.json")


def main():
    built = {(role, place): build(role, place) for role in ROLES for place in CITIES}
    register()
    for a in sys.argv[1:]:
        if a.startswith("--preview="):
            sheet = Image.new("RGBA", (48 * 5 * 5, 48 * 3), "#8c8a72")
            for (role, place), im in built.items():
                size = im.height // 4
                i, j = list(CITIES).index(place), list(ROLES).index(role)
                for k, (row, frame) in enumerate(((2, 0), (0, 0), (1, 2), (3, 2), (2, 4))):
                    sheet.alpha_composite(im.crop((frame * size, row * size, (frame + 1) * size, (row + 1) * size)), (i * 240 + k * 46, j * 48 + 48 - size))
            grid = Image.new("RGBA", (240 * 2, 48 * 9), "#8c8a72")
            for i in range(5):
                grid.paste(sheet.crop((i * 240, 0, i * 240 + 240, 144)), ((i % 2) * 240, i // 2 * 144))
            path = Path(a.split("=", 1)[1])
            path.parent.mkdir(parents=True, exist_ok=True)
            grid.resize((grid.width * 3, grid.height * 3), Image.NEAREST).save(path)


if __name__ == "__main__":
    main()
