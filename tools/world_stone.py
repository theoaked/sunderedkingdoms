"""Fonte de pedra das praças, as oito estátuas dos deuses e os dois palcos ao ar livre."""
from math import cos, pi, sin, sqrt
from pathlib import Path
from PIL import Image, ImageDraw
from voxel_art import noise, ramp


def fountain(v, flowing=True, compact=False):
    """Coursed paving stones, square basin and four spillways."""
    v.ramps.update(ashlar=ramp("#938976"), joint=ramp("#574d43"),
                   pool=ramp("#367789"), foam=ramp("#bfdad1"))
    rx, ry = (16, 11) if compact else (30, 16)
    def slab(w, d, z, h, level):
        v.box(20-w, 18-d, z, 20+w, 18+d, z+h-1, "joint")
        for y in range(-d, d+1, 7):
            for x in range(-w-(6 if (y+d)//7%2 else 0), w+1, 12):
                a,b = max(x,-w), min(x+10,w)
                if a>b:
                    continue
                t = level + noise(x,y,z)%3-1
                v.box(20+a,18+y,z,20+b,18+min(y+5,d),z+h-1,"ashlar",t)
                for i in range(a,b+1):
                    v.put(20+i,18+y,z+h-1,"ashlar",t+1)
    slab(rx,ry,0,3,0)
    slab(rx-2,ry-2,3,4,-1)
    slab(rx-1,ry-1,7,2,1)
    v.cut(24-rx,22-ry,6,16+rx,14+ry,9)
    for x in range(24-rx,17+rx):
        for y in range(22-ry,15+ry):
            t = noise(x//4,y)%3
            v.put(x,y,6,"pool" if flowing else "ashlar", t-1 if flowing else -2)
    v.box(15,13,7,25,23,9,"ashlar",1)
    v.box(17,15,10,23,21,19,"ashlar")
    v.box(16,14,16,24,22,17,"bronze")
    slab(8,6,19,3,1)
    v.box(14,14,22,26,22,22,"pool" if flowing else "joint")
    v.box(18,16,23,22,20,25,"bronze")
    v.box(19,17,26,21,19,27,"gold")
    if flowing:
        for dx,dy in [(1,0),(-1,0),(0,1),(0,-1)]:
            for z in range(7,24):
                r = (8 if dx else 6) + (1 if z>=21 else 2)
                for i in range(-1,2):
                    v.put(20+dx*r+i*dy,18+dy*r+i*dx,z,"foam" if i==-1 or (i+z)%7==0 else "crystal",z%3-1)
            for i in range(-3,4):
                v.put(20+dx*r+i*dy,18+dy*r+i*dx,7,"foam",i%3-1)


SOURCE = Path(__file__).resolve().parents[1] / "assets/tiles/src_sacred/Oito.png"


def statue(god, style):
    """A arte original já é vista de frente."""
    with Image.open(SOURCE) as atlas:
        return atlas.convert("RGBA").crop((god*64, style*64, god*64+64, style*64+64))


def rim(im, sides, cx, cy, rx, ry, height, face, keep=()):
    """Refaz a borda de um palco poligonal: o topo fica e a face desce reta."""
    points = [(cx+rx*sin(2*pi*k/sides), cy+ry*cos(2*pi*k/sides)) for k in range(sides)]
    top = Image.new("1", im.size)
    ImageDraw.Draw(top).polygon(points, fill=1)
    top, px = top.load(), im.load()
    lip, ink = px[int(cx-rx)+3, int(cy)], (43, 32, 46, 255)
    joints = {round(x) for x, y in points if y > cy-1}
    for x in range(im.width):
        column = [y for y in range(im.height) if top[x, y]]
        last = column[-1] if column else -99
        for y in range(im.height):
            if any(a <= x <= c and b <= y <= d for a, b, c, d in keep):
                continue
            if top[x, y]:
                if px[x, y][3] < 255:
                    px[x, y] = lip
            elif last < y <= last+height:
                j = y-last
                shade = 14-int(26*(x-cx+rx)/(2*rx)) + (16 if j == 1 else -14 if j > height-3 else 0) + noise(x//3, y)%3*3
                px[x, y] = ink if j == height or x in joints else tuple(max(0, min(255, c+shade)) for c in face)+(255,)
            else:
                px[x, y] = (0, 0, 0, 0)


# Centro do tampo de cada pedestal do Círculo dos Nove, de trás para a frente.
STOOLS = [(94, 46), (147, 46), (187, 69), (53, 70), (197, 105), (44, 105), (170, 137), (71, 137), (120, 149)]


def nine():
    """Círculo dos Nove: palco e pedestais com os lados na vertical."""
    with Image.open(SOURCE.with_name("nove.png")) as source:
        old = source.convert("RGBA")
    im = old.copy()
    px, was = im.load(), old.load()
    hidden = Image.new("1", im.size)
    d = ImageDraw.Draw(hidden)
    for x, y in STOOLS:
        for k in range(15):
            d.ellipse((x-19, y-14+k, x+19+(k*5+13)//14, y+13+k), fill=1)
    hidden = hidden.load()
    floor = [(x, y, was[x, y]) for y in range(30, 172) for x in range(24, 217)
             if not hidden[x, y] and was[x, y][3] and 105 < was[x, y][0] < 185 and 20 < was[x, y][0]-was[x, y][2] < 60]
    for y in range(im.height):
        for x in range(im.width):
            if hidden[x, y] and was[x, y][3]:
                # O piso descoberto mais próximo, sem contar contornos.
                px[x, y] = min(floor, key=lambda p: (p[0]-x)**2+(p[1]-y)**2)[2]
    rim(im, 9, 120, 97, 111.5, 79.5, 9, (140, 116, 90))
    for cx, cy in STOOLS:
        gold, stone, dark = was[94, 60], was[94, 65], was[94, 70]
        bands = [dark]*2+[gold]*3+[stone]*4+[gold]*2+[dark]*3
        for x in range(cx-19, cx+20):
            for j in range(len(bands), 0, -1):
                r = 19 if j > 9 else 17.5
                u = (x-cx)/r
                if abs(u) > 1:
                    continue
                y = int(cy+12.6*sqrt(1-u*u))+j
                edge = abs(x-cx) > r-1.2 or j == len(bands)
                px[x, y] = (43, 32, 46, 255) if edge else tuple(max(0, min(255, int(c+20-46*(u+1)/2))) for c in bands[j-1][:3])+(255,)
        for x in range(cx-18, cx+19):
            for y in range(cy-13, cy+14):
                if ((x-cx)/17.6)**2+((y-cy)/12.7)**2 <= 1:
                    px[x, y] = was[x, y]
    # O bilhete na borda do pedestal riscado.
    im.paste(old.crop((123, 153, 139, 167)), (123, 153))
    im.save(SOURCE.parents[1] / "sacred/nove.png")


def kaelor():
    """Palco de Kaelor. A escada já era reta."""
    with Image.open(SOURCE.with_name("kaelor.png")) as source:
        im = source.convert("RGBA")
    rim(im, 24, 144.5, 142.5, 133.5, 76, 8, (112, 104, 118), [(116, 201, 171, 239)])
    im.save(SOURCE.parents[1] / "sacred/kaelor.png")


def statues():
    atlas = Image.new("RGBA", (512, 64*18))
    for j in range(18):
        for i in range(8):
            atlas.paste(statue(i, j), (64*i, 64*j))
    atlas.save(SOURCE.parent.parent/"sacred/Oito.png")


if __name__ == "__main__":
    statues()
    nine()
    kaelor()
