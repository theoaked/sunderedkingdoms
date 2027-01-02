"""Build native-resolution world props without regenerating characters or inventory art."""
import json

from PIL import Image
import build_furniture as furniture
import build_quest_props as quest
import build_quest_props_bastiao as bastiao
import build_quest_props_fortefrio as frost
import build_quest_props_lore as lore
import build_quest_props_mundo as world
import build_quest_props_porto as porto
import build_quest_props_solmorto as sol

OUT = quest.ROOT / "assets/tiles"
SHEETS = {
    "town": "well fountain signpost market_stall market_armas market_armaduras market_pocoes market_magia market_guilda market_banco forge oven crate barrel chest chest_open",
    "story": "tablet book notice letters scale knots cups plates candles toy sacks basin idol bones seat bell",
    "trail": "cairn brazier totem altar satchel clue wreck b_stump grave campfire bench anvil cage sol_jars rune banner",
    "craft": "oven_off brazier_off campfire_off candles_off sol_font rune_off b_slate b_marco sol_desk relogio corneta gate crystal herbs lever lever_on",
}


def stall(v, kind):
    cloth, goods = {
        "stall": ("red", "leaf"), "armas": ("red", "iron"),
        "armaduras": ("sea", "iron"), "pocoes": ("moss", "bloom"),
        "magia": ("bloom", "crystal"), "guilda": ("cloth", "bronze"),
        "banco": ("sea", "gold"),
    }[kind]
    v.box(6, 14, 0, 34, 25, 9, "wood", 0, "x", 4)
    v.box(5, 13, 10, 35, 26, 11, "bark", 1, "x")
    for x in (7, 32):
        v.box(x, 12, 0, x+1, 14, 26, "bark", 0, "z")
        v.box(x, 23, 0, x+1, 25, 22, "bark", 1, "z")
        v.box(x, 26, 6, x+1, 26, 7, "bronze", 1)
    for x in range(5, 36):
        mat = cloth if (x-5)//5 % 2 == 0 else "paper"
        for y in range(10, 27):
            z = 27 - (y-10)//4
            v.box(x, y, z-1, x, y, z, mat)
        v.box(x, 26, 20 + int(x%5 == 0), x, 26, 22, mat)
    for x in (12, 20, 28):
        if kind == "armas":
            v.box(x, 21, 12, x+1, 22, 19, goods, 1)
            v.box(x-2, 21, 14, x+3, 22, 14, "gold")
        elif kind == "banco":
            v.cyl(x, 22, 12, 13+x%3, 3, goods, 1, cap="gold")
        else:
            v.ball(x, 22, 14, 3, 3, 3, goods if x != 20 or kind != "stall" else "red")
            if kind == "pocoes":
                v.cyl(x, 22, 16, 18, 1, "crystal", 1)


def town(v, key):
    if key.startswith("market_"):
        stall(v, key[7:])
    elif key == "forge":
        lore.oven(v, True)
        v.box(7, 10, 0, 11, 26, 13, "iron", -1)
        v.box(6, 10, 14, 12, 26, 16, "iron", 1)
        v.box(12, 25, 0, 28, 28, 2, "dark")
        v.box(14, 25, 3, 26, 27, 3, "fire", 1)
    elif key == "signpost":
        v.box(19, 17, 0, 21, 20, 25, "bark", 0, "z")
        for z, direction in [(17, 1), (10, -1)]:
            for i in range(-2, 3):
                v.box(11, 21, z+i, 29, 22, z+i, "wood", 1)
                x = 20 + direction*(12-abs(i))
                v.box(x-2, 21, z+i, x+2, 22, z+i, "wood", 1)
            v.front_at(20, z, "bronze", 2)
    elif key == "well":
        v.cyl(20, 18, 0, 9, 12, "stone", 0, bands={3: ("dark", 0), 9: ("stone", 2)})
        v.cyl(20, 18, 10, 10, 9, "sea", -3)
        for x in (9, 30):
            v.box(x, 17, 9, x+1, 19, 26, "wood", 0, "z")
        v.roll(9, 31, 19, 19, 1, 1, "iron")
        v.cyl(20, 19, 11, 20, 1, "rope")
        for y in range(8, 29):
            z = 31 - abs(18-y)//2
            v.box(6, y, z-1, 34, y, z, "red", y%3-1, "y", 5)
    elif key in ("fountain", "sol_font"):
        from world_stone import fountain
        fountain(v, key == "fountain")
    else:
        raise KeyError(key)


def scenery():
    sacred = OUT / "sacred"
    lamps = Image.new("RGBA", (64, 80*5))
    for i, style in enumerate(furniture.STYLES):
        model = furniture.build_model("lamp", style)
        im, x, y = model.render()
        assert 0 <= 32+x <= 64-im.width and 0 <= 44+y <= 80-im.height
        lamps.paste(im, (32+x, 80*i+44+y))
    lamps.save(sacred / "lamps.png")

    v = quest.volume()
    for z,h,w in [(0,4,9),(5,2,8),(8,28,6),(37,2,8),(40,3,10)]:
        v.box(20-w,18-w,z,20+w,18+w,z+h,"stone",1 if w>6 else 0)
        v.box(20-w,18-w,z,20+w,18+w,z,"gold" if w==8 else "dark")
    for z in range(10,36):
        v.front_at(17,z,"dark",0)
        v.front_at(23,z,"dark",0)
    v.front(18,30,["#####"," # # ","  #  "," # # ","#####"],{"#":("gold",1)})
    im, x, y = v.render()
    frame = Image.new("RGBA",(80,80))
    assert 0 <= 40+x <= 80-im.width and 0 <= 38+y <= 80-im.height
    frame.paste(im,(40+x,38+y))
    frame.save(sacred / "pillar.png")

    for name in ("candles", "table"):
        v = quest.volume()
        if name == "candles":
            v.cyl(20,18,0,3,7,"dark",0,bands={2:("gold",1)})
            v.cyl(20,18,4,14,3,"stone",0,bands={11:("gold",0)})
            v.cyl(20,18,15,18,7,"stone",1,cap="dark")
            for x,h in [(15,25),(20,29),(25,24)]:
                v.cyl(x,18,19,h,1.5,"white",1)
                v.board(x,19,h+1,furniture.flame_image(x%4,5,7))
            origin = (48,46)
            frame = Image.new("RGBA",(64,64))
        else:
            v.box(-10,7,0,50,29,3,"dark",0)
            v.box(-8,8,4,48,28,11,"stone",1)
            v.box(-12,6,12,52,30,14,"white",0)
            v.box(12,6,15,28,30,15,"dark",-1)
            v.box(12,30,2,28,31,14,"dark",-1)
            for a in (12,28):
                v.box(a,6,15,a,31,15,"gold")
                v.box(a,31,2,a,31,14,"gold")
            for a in (-6,46):
                v.cyl(a,24,15,17,3,"gold")
                v.cyl(a,24,18,22,1.5,"white")
                v.board(a,24,23,furniture.flame_image(2,5,7))
            origin = (56,32)
            frame = Image.new("RGBA",(96,64))
        im,x,y = v.render()
        ox,oy = origin[0]-20+x, origin[1]-18+y
        assert 0<=ox<=frame.width-im.width and 0<=oy<=frame.height-im.height,(name,ox,oy,im.size)
        frame.paste(im,(ox,oy))
        frame.save(sacred / (name+".png"))

    v = quest.volume()
    v.shade = False
    for x in range(10, 95, 11):
        v.roll_y(x, 6+x%3, 94-x%4, 2, 5, 2, "wood", x%3-1, grain=True)
    for y in (17, 48, 81):
        v.box(8,y,5,94,y+2,5,"bark",1,"x")
        for x in range(10, 95, 11):
            v.box(x-1,y-1,5,x+1,y+3,6,"rope",0)
    im,x,y = v.render()
    assert 0 <= x <= 96-im.width and 0 <= y <= 96-im.height, (x,y,im.size)
    frame = Image.new("RGBA",(96,96))
    frame.paste(im,(x,y))
    frame.save(OUT / "raft.png")


def main():
    scenery()
    modules = [quest, bastiao, frost, lore, world, sol]
    models = {}
    for module in modules:
        quest.build(module.KINDS, OUT / module.__name__[6:], module.__name__ + ".py")
        models.update(module.KINDS)
    porto.props()
    meta = {}
    for index, (name, keys) in enumerate(SHEETS.items()):
        sheet = Image.new("RGBA", (320, 320))
        for i, key in enumerate(keys.split()):
            base = key.removesuffix("_off").removesuffix("_on")
            if base in ("crate", "barrel", "chest", "chest_open"):
                v = furniture.build_model(base.split("_")[0], "bastiao", int(key == "chest_open"))
                x, y = 0, 0
            else:
                v = quest.volume()
                x, y = -4, 4
                if base in models and base != "sol_font":
                    models[base](v, key in {"campfire", "brazier", "candles", "oven", "rune", "lever_on", "book"})
                else:
                    town(v, base)
            im, left, top = v.render()
            assert max(im.size) <= 80, (key, im.size)
            ox, oy = i%4*80, i//4*80
            sheet.paste(im, (ox, oy))
            meta[key] = [index, ox, oy, *im.size, x+left, y+top]
        sheet.save(OUT / (name + "_relics.png"))
    (OUT / "relics.json").write_text(json.dumps(meta, indent=1) + "\n", encoding="utf8")


if __name__ == "__main__":
    main()
