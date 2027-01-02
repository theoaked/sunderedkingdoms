"""Audit PNGs, native world frames and seamless terrain. Run from any directory."""
import csv
import json
from pathlib import Path

import numpy as np
from PIL import Image

from build_tiles_v6 import LAYOUT
from build_world_props import SHEETS
from voxel_art import Volume, TURN

ROOT = Path(__file__).resolve().parents[1]
TILES = ROOT / "assets/tiles"
QA = ROOT / ".godot/worldqa"
REDRAWN = {"Oito", "courts", "courts_hall", "raft", "furniture", "vehicles", "relief",
           "world_tiles", "biome_tiles", "biome_blend", "lamps", "pillar", "structure_props", "table", "candles"}


def data(name):
    return json.loads((TILES / (name+".json")).read_text(encoding="utf8"))


def inventory():
    rows = []
    for p in sorted((ROOT / "assets").rglob("*.png")):
        with Image.open(p) as im:
            im.load()
            status = "excluded"
            if TILES in p.parents:
                status = "preserved"
                if p.relative_to(TILES).parts[0].startswith("src_"):
                    status = "source"
                elif p.stem in REDRAWN or p.stem.startswith("quest_props") or p.stem.endswith("_relics"):
                    status = "rebuilt"
            rows.append((p.relative_to(ROOT).as_posix(), *im.size, im.mode, status))
    with (QA / "inventory.csv").open("w", newline="", encoding="utf8") as f:
        writer = csv.writer(f)
        writer.writerow(["path", "width", "height", "mode", "scope"])
        writer.writerows(rows)
    print(len(rows), "PNGs decoded", {k: sum(row[-1] == k for row in rows) for k in sorted({r[-1] for r in rows})})


def frame(im, rect, key):
    x,y,w,h = rect[:4]
    assert min(x,y)>=0 and min(w,h)>0 and x+w<=im.width and y+h<=im.height, (key,rect)
    tile = im.crop((x,y,x+w,y+h))
    assert tile.getbbox(), (key,rect)
    return tile


def frames():
    v = Volume(32, 32, {}, (0,0,0))
    for facing, rotate in TURN.items():
        x,y = rotate(12,19,32,32)
        for z in range(65):
            assert v.project((12,19,z),facing)==(x,y-z)
    f = data("furniture")
    im = Image.open(TILES / "furniture.png")
    total = 0
    for key, versions in f["sprites"].items():
        assert set(versions)==set(f["styles"])
        for facings in versions.values():
            assert set(facings)==set(TURN)
            for poses in facings.values():
                assert len(poses) == f["kinds"][key]["frames"]
                for rect in poses:
                    frame(im,rect,key)
                    total += 1
    print(total, "furniture frames")
    total = 0
    for path in sorted(TILES.glob("quest_props*.json")):
        im = Image.open(path.with_suffix(".png"))
        for key, kind in data(path.stem)["kinds"].items():
            assert len(kind["frames"])==2
            for f in kind["frames"]:
                tile = frame(im,f["rect"],key)
                assert all(isinstance(c,int) for c in f["anchor"])
                assert max(tile.size)<=80, key
                total += 1
    print(total, "quest frames")
    meta = data("relics")
    for i,(name,keys) in enumerate(SHEETS.items()):
        im = Image.open(TILES / (name+"_relics.png"))
        for key in keys.split():
            assert meta[key][0] == i
            frame(im,meta[key][1:],key)
    assert len(meta)==64
    fleet = data("vehicles")
    im = Image.open(TILES / "vehicles.png")
    w,h = fleet["frame"]
    for key,item in fleet["sprites"].items():
        y,x = divmod(item["index"],fleet["columns"])
        tile = frame(im,(x*w,y*h,w,h),key)
        l,t,r,b = tile.getchannel("A").point(lambda a: 255 if a==255 else 0).getbbox()
        assert 0<l<r<w and 0<t<b<h
        assert item["art"] == [l-fleet["pivot"][0],t-fleet["pivot"][1],r-l,b-t]
    print(len(meta), "relics and",len(fleet["sprites"]),"vehicle frames")
    with Image.open(TILES / "sacred/Oito.png") as statues, Image.open(TILES / "src_sacred/Oito.png") as source:
        assert statues.size == source.size == (8*64, 18*64)
        assert statues.convert("RGBA").tobytes() == source.convert("RGBA").tobytes()
    print("144 statue frames")
    for name in REDRAWN:
        path = (TILES / "sacred" if name in ("Oito","pillar","lamps","table","candles") else TILES) / (name+".png.import")
        options = path.read_text(encoding="utf8")
        assert "mipmaps/generate=false" in options and "process/size_limit=0" in options, name


def terrain():
    layouts = {"world_tiles": {k:(x,y) for y,row in enumerate(LAYOUT) for x,k in enumerate(row)},
               "biome_tiles": data("biome_tiles")["tiles"], "biome_blend": data("biome_blend")["tiles"]}
    samples = []
    for sheet,layout in layouts.items():
        im = Image.open(TILES / (sheet+".png")).convert("RGBA")
        assert im.width%32==im.height%32==0
        for key,(x,y,*_) in layout.items():
            tile = frame(im,(x*32,y*32,32,32),key)
            if sheet=="biome_blend":
                assert set(tile.getchannel("A").tobytes()) <= {0,255},key
                continue
            if tile.getchannel("A").getextrema() != (255,255) or "wall" in key:
                continue
            a = np.asarray(tile,dtype=int)[:,:,:3]
            for axis in (0,1):
                delta = np.abs(a-np.roll(a,1,axis)).mean(axis=(1-axis,2))
                # Compare the wrap to internal joins, allowing deliberate mortar lines.
                assert delta[0] <= max(delta[1:])+12, (key,axis,delta[0])
            samples.append(tile)
    out = Image.new("RGB",(8*100,((len(samples)+7)//8)*100),"#201915")
    for i,tile in enumerate(samples):
        for y in range(3):
            for x in range(3):
                out.paste(tile,(i%8*100+x*32,i//8*100+y*32))
    out.save(QA / "repeats.png")
    print(len(samples),"opaque repeats and",len(layouts["biome_blend"]),"transition masks")


if __name__ == "__main__":
    QA.mkdir(parents=True,exist_ok=True)
    frames()
    terrain()
    inventory()
