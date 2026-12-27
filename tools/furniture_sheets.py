"""Pranchas de conferência da mobília. Chamado por build_furniture.py --sheets=<pasta>."""
from PIL import Image

from build_furniture import CATALOG, FACINGS, ROOT, SLOTS, STYLES

FLOORS = {"bastiao": "#b57a44", "altarrubra": "#bc8054", "porto_bruma": "#c59064", "solmorto": "#daab72", "fortefrio": "#946047"}
ROWS = {"bastiao": 0, "altarrubra": 3, "porto_bruma": 7, "solmorto": 1, "fortefrio": 2}
GEAR = {"weapon_rack": ["iron_sword", "iron_spear"], "armor_stand": ["iron_helmet", "plate_armor", "iron_shield"], "showcase": ["regalia_{}"]}
# (móvel, x, y, face) nas células da planta.
HOME = [("rug", 3, 3, "s"), ("bookshelf", 1, 1, "s"), ("fireplace", 3, 1, "s"), ("wardrobe", 5, 1, "s"), ("bed", 1, 2, "s"),
        ("lamp", 2, 2, "s"), ("chair", 2, 4, "e"), ("table", 3, 4, "s"), ("chair", 4, 4, "w"), ("chest", 6, 2, "s"),
        ("armor_stand", 6, 3, "s"), ("showcase", 5, 3, "s"), ("plant", 1, 5, "s"), ("weapon_rack", 5, 5, "s")]
INN = [("bed", 1, 1, "s"), ("bed", 3, 1, "s"), ("chest", 2, 1, "s"), ("bed", 5, 1, "s"), ("bed", 7, 1, "s"), ("lamp", 6, 1, "s"),
       ("bed_double", 11, 1, "s"), ("wardrobe", 9, 1, "s"), ("counter", 1, 6, "e"), ("barrel", 1, 5, "s"), ("crate", 1, 8, "s"),
       ("fireplace", 11, 5, "s"), ("table_long", 9, 7, "s"), ("bench", 9, 8, "n"), ("chair", 11, 7, "w"), ("stool", 8, 7, "s"),
       ("plant", 4, 5, "s"), ("table_long", 3, 7, "e"), ("bench", 4, 7, "w"), ("bookshelf", 7, 5, "s"), ("lamp", 12, 8, "s")]


def person(name):
    im = Image.open(ROOT / "assets/chars" / f"{name}.png").convert("RGBA")
    size = im.height // 4
    return im.crop((0, 2 * size, size, 3 * size))


def scene(art, anchors, style, plan, spots, people, exposed=True):
    from build_houses import LARGE, LARGE_ROW
    w, h, _, x0, _ = LARGE[plan]
    house = Image.open(ROOT / "assets/tiles/houses_large.png").convert("RGBA")
    y0 = LARGE_ROW * ROWS[style]
    out = Image.new("RGBA", (w * 32 + 16, h * 32 + 32), "#5d7350")
    out.alpha_composite(house.crop((x0, y0, x0 + w * 32, y0 + h * 32)), (8, 24))
    todo = []
    for kind, x, y, face in spots:
        size = CATALOG[kind][0]
        deep = size[0] if face in "ew" else size[1]
        todo.append((-1 if kind == "rug" else (y + deep - 1) * 2, kind, x, y, face))
    for name, x, y in people:
        todo.append((y * 2 + 1, name, x, y, ""))
    for _, kind, x, y, face in sorted(todo, key=lambda t: t[0]):
        px, py = 8 + x * 32, 24 + y * 32
        if not face:
            im = person(kind)
            out.alpha_composite(im, (px + 16 - im.width // 2, py + 30 - im.height))
            continue
        im, dx, dy = art[kind, style, face][0]
        out.alpha_composite(im, (px + dx, py + dy))
        if exposed and kind in SLOTS:
            for (ax, ay), (_, size), item in zip(anchors[kind][face], SLOTS[kind], GEAR[kind]):
                ic = Image.open(ROOT / "assets/sprites/items" / f"{item.format(style)}.png").convert("RGBA").resize((size, size), Image.NEAREST)
                out.alpha_composite(ic, (px + ax - size // 2, py + ay - size // 2))
    return out


def sheets(folder, art, anchors):
    folder.mkdir(parents=True, exist_ok=True)
    for style in STYLES:
        cells = []
        for kind, row in CATALOG.items():
            for face in FACINGS if kind not in ("rug", "barrel", "stool", "lamp", "plant", "anvil", "crate") else "s":
                w, h = row[0] if face in "sn" else row[0][::-1]
                frames = art[kind, style, face] if face == "s" else art[kind, style, face][:1]
                for im, dx, dy in frames:
                    c = Image.new("RGBA", (w * 32 + 28, h * 32 + 56), FLOORS[style])
                    c.alpha_composite(im, (16 + dx, 48 + dy))
                    cells.append(c)
        x, y, tall, spots = 0, 0, 0, []
        for c in cells:
            if x + c.width > 640:
                x, y, tall = 0, y + tall, 0
            spots.append((x, y))
            x, tall = x + c.width, max(tall, c.height)
        out = Image.new("RGBA", (640, y + tall), FLOORS[style])
        for c, p in zip(cells, spots):
            out.paste(c, p)
        out.resize((out.width * 3, out.height * 3), Image.NEAREST).save(folder / f"moveis_{style}.png")
        home = scene(art, anchors, style, "home", HOME, [("pl_npc_merchant", 3, 5), ("pl_npc_villager", 4, 2)])
        home.resize((home.width * 3, home.height * 3), Image.NEAREST).save(folder / f"sala_{style}.png")
        inn = scene(art, anchors, style, "inn", INN, [("pl_npc_healer", 2, 6), ("pl_npc_merchant", 6, 4), ("pl_npc_guard", 6, 7), ("pl_npc_villager", 10, 4), ("pl_npc_blacksmith", 6, 2)])
        inn.resize((inn.width * 2, inn.height * 2), Image.NEAREST).save(folder / f"estalagem_{style}.png")
    print(f"pranchas em {folder}")
