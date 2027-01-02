"""Casas na vista reta. Uso na raiz do projeto: python tools/build_houses.py.

Cada pixel do desenho cai na célula em que está: a parede ocupa só a própria
célula e nunca entra na fileira do cômodo. De norte a sul veem-se a face sul
e o topo; a leste e a oeste, só a faixa do topo, no meio da célula.
"""
from pathlib import Path
from random import Random

from PIL import Image, ImageColor, ImageDraw

OUT = Path(__file__).resolve().parents[1] / "assets" / "tiles" / "houses.png"
LARGE_OUT = OUT.with_name("houses_large.png")
# Formatos produzidos por build_overworld e build_town_tiles. A porta
# é a própria célula transitável, medida a partir do canto noroeste.
PLANS = [(5, 4, (0, 1)), (5, 4, (0, 2)), (5, 6, (4, 2)), (5, 4, (4, 2)),
         (6, 4, (2, 0)), (6, 4, (3, 0)), (6, 4, (2, 3)), (6, 4, (3, 3))]
# Plantas grandes em houses_large.png: tamanho, porta ao sul, coluna no atlas
# e divisórias (eixo, linha ou coluna, primeira e última célula, vãos).
# As linhas de 320 px seguem COLORS.
LARGE = {
    "inn": (14, 10, (6, 9), 0, [("y", 4, 1, 3, ()), ("y", 8, 1, 3, ()), ("x", 4, 1, 12, (2, 6, 10))]),
    "home": (8, 7, (3, 6), 448, []),
    "workshop": (7, 5, (3, 4), 704, []),
    "stable": (8, 6, (3, 5), 960, []),
    "tavern": (10, 8, (4, 7), 1216, [("y", 4, 1, 2, ()), ("x", 3, 1, 8, (2, 6))]),
}
LARGE_ROW = 320
# Prédios das cidades em houses_civic.png, uma linha por bioma (mesmas plantas
# de PLANS em build_overworld.gd e CIVIC_PLANS em overworld_relief.gd).
CIVIC_OUT = OUT.with_name("houses_civic.png")
CIVIC = {
    "shop": (9, 7, (4, 6), []),
    "bank": (10, 8, (4, 7), [("y", 6, 1, 2, ()), ("x", 3, 6, 8, (7,))]),
    "guild": (14, 10, (6, 9), [("y", 9, 1, 4, ()), ("x", 5, 9, 12, (11,))]),
    "lodge": (20, 12, (9, 11), [("y", 4, 1, 3, ()), ("y", 8, 1, 3, ()), ("y", 13, 1, 3, ()), ("x", 4, 1, 13, (2, 6, 10))]),
    "temple": (12, 11, (5, 10), []),
    "tribunal": (14, 10, (6, 9), [("y", 8, 1, 5, ()), ("x", 6, 8, 12, (10,))]),
    "jail": (12, 9, (5, 8), [("y", 4, 1, 3, ()), ("y", 8, 1, 3, ()), ("x", 4, 1, 10, (2, 6, 9))]),
    "barracks": (10, 8, (4, 7), []),
    "cottage": (7, 6, (3, 5), []),
}
CIVIC_ROW = 384
# Tapetes de cada prédio: [desenho, x, y].
CIVIC_RUGS = {
    "shop": [("rug", 144, 128)], "bank": [("rug", 144, 160)], "guild": [("carpet", 160, 192)],
    "lodge": [("carpet", 256, 224), ("rug", 512, 256)], "temple": [("rug", 176, 128), ("rug", 176, 208), ("rug", 176, 288)],
    "tribunal": [("carpet", 128, 128)], "barracks": [("rug", 144, 176)], "cottage": [("rug", 112, 112)],
}
LARGE_WIDTH = 1536
# Peças soltas do haras, sob a planta dele: [x, y, largura, altura] a partir
# da coluna 960. A meia-porta das baias passa na frente dos animais.
STABLE_X = 960
STABLE_ROWS = {"gate": (0, 192, 256, 32), "hay": (0, 224, 64, 48), "trough": (64, 224, 64, 48),
               "rack": (128, 224, 64, 48), "bale": (192, 224, 64, 48)}
# Terra batida e palha das baias, na ordem de COLORS.
EARTH = ("#8b6541", "#c99c62", "#7c5f50", "#a4754d")
STRAW = ("#e9cb78", "#f6df97", "#dcc58a", "#f0cd74")
# Linhas de HOUSE_BIOMES em overworld_relief.gd. Duas séries de quatro
# regiões, com as mesmas plantas em ambas.
FOREST, DESERT, SNOW, PLAINS = range(4)
# Parede, topo, pilar, fundação, piso e tecido.
COLORS = [
    ("#d5b983", "#ffdf9f", "#734125", "#736c58", "#b57a44", "#88302d"),
    ("#efb76b", "#ffe19d", "#b06335", "#ae6240", "#daab72", "#136c73"),
    ("#79503d", "#edffff", "#533237", "#687285", "#946047", "#254879"),
    ("#f0dfb9", "#e2864d", "#8e604c", "#958374", "#bc8054", "#2f5b84"),
    ("#cda06c", "#e6ba78", "#653731", "#777462", "#9e663f", "#305f3e"),
    ("#e5965c", "#ffcd86", "#9c4d35", "#935035", "#d9985f", "#943445"),
    ("#936042", "#ecffff", "#613930", "#596274", "#a6714a", "#872f39"),
    ("#ffedcc", "#b95434", "#85503a", "#94806e", "#c59064", "#386763"),
]
INK = "#382328"
# BEAM é a grossura da parede. Topo e face somam exatamente uma célula.
BEAM = 10
HEIGHT = 32 - BEAM
# Coluna da faixa das paredes leste e oeste, no meio da célula.
SIDE = 16 - BEAM//2


def tint(color, value):
    return tuple(min(255, max(0, c + value)) for c in ImageColor.getrgb(color))


def foliage(d, x, y, length, rng, flower):
    """Ramos que descem do frechal e pequenas flores entre as folhas."""
    for i in range(0, length, 2):
        u = x + rng.choice((-1, 0, 1))
        v = y+i
        d.line((u,v,u,v+3),"#34442b")
        a = u + (-2 if i % 4 else 1)
        d.rectangle((a,v,a+2,v+2),"#314328")
        d.line((a,v,a+2,v),rng.choice(("#8ca739","#c2c95b","#668633")))
        d.line((a,v+1,a+1,v+1),"#587333")
        if i == 4:
            d.rectangle((a,v,a+1,v+1),flower)
            d.point((a,v),"#fff0b0")


def arch(d, alt):
    # Nicho em arco, dupla moldura de arenito e treliça de bronze.
    for r, color in [(10,"#9e482e"),(9,"#ffd586"),(7,"#75342a"),(6,"#352034")]:
        d.rectangle((16-r,11,16+r,18), color)
        if alt:
            d.polygon([(16-r,11),(16-r+2,11-r//2),(16,11-r),(14+r,11-r//2),(16+r,11)],color)
        else:
            d.pieslice((16-r,11-r,16+r,11+r),180,360,color)
    for y in range(6,18):
        for x in range(11,22):
            if abs(x-16) > y-6 or (x+y)%6 == 0 or (x-y)%6 == 0:
                continue
            d.point((x,y),("#f19d35" if y<13 else "#b4512b") if alt else "#4a9b9c")
    d.line((16,6,16,18),"#432036")
    d.rectangle((14,1,18,4),"#884322")
    d.rectangle((15,1,17,3),"#ffd66c")
    d.rectangle((5,18,27,20),"#74362a")
    d.line((5,18,27,18),"#ffe5a1")


def panel(material, kind, rng):
    """Face plana. A linha zero fica junto à viga superior."""
    biome, alt = material % 4, material >= 4
    surface,_,wood,stone,_,_ = COLORS[material]
    im = Image.new("RGBA", (32, HEIGHT), surface)
    d = ImageDraw.Draw(im)
    for _ in range(130):
        x, y = rng.randrange(32), rng.randrange(HEIGHT)
        d.line((x,y,x+rng.randrange(3),y),tint(surface, rng.randint(-9, 9)))
    for j in range(2):
        y = 18 + j*4
        for x in range(-6*j, 32, 12):
            c = rng.randint(-12, 9)
            d.rectangle((x,y,x+11,y+3),tint(stone,c-49))
            d.line((x+1,y,x+10,y),tint(stone,c+30))
            d.rectangle((x+1,y+1,x+10,y+2),tint(stone,c))
    d.line((0,0,31,0),tint(wood,-22))
    d.line((0,1,31,1),tint(surface,-26))
    d.line((0,17,31,17),tint(wood,-16))
    if biome == SNOW:
        # Troncos empilhados. Geada acumulada sob a beirada da parede.
        for y in (0,6,12):
            for j,delta in enumerate((12,24,5,0,-18,-45)):
                d.line((0,y+j,31,y+j),tint(surface,delta))
            x = rng.randrange(5,26)
            d.line((x-4,y+2,x+2,y+2),tint(surface,-10))
            d.ellipse((x,y+1,x+3,y+3),outline=tint(surface,-24))
    elif biome == DESERT:
        # Faixa de azulejo no pé da parede.
        d.rectangle((0,HEIGHT-3,31,HEIGHT-1),"#114d62" if alt else "#12676b")
        for x in range(0,32,8):
            d.line((x+7,HEIGHT-3,x+7,HEIGHT-1),"#66322a")
            d.line((x+2,HEIGHT-2,x+4,HEIGHT-2),"#e6b756")
            d.line((x+3,HEIGHT-3,x+3,HEIGHT-1),"#e6b756")
            d.point((x+3,HEIGHT-2),"#fce7b7")
        d.line((0,HEIGHT-4,31,HEIGHT-4),"#ffc478")
        d.line((0,1,31,1),"#bc6535")
        for x in (3,26):
            d.line((x,6,x+4,6),tint(surface,-26))
            d.line((x,7,x+4,7),tint(surface,20))
    elif biome == FOREST and kind in ("plain", "lamp"):
        for x,dx in [(2,10),(29,-10)]:
            d.line((x,12,x+dx,1),INK,4)
            d.line((x,11,x+dx,0),wood,3)
            d.line((x,10,x+dx,0),tint(wood,37))
    if kind == "window" and biome == DESERT:
        arch(d,alt)
    elif kind == "window":
        d.rectangle((6,3,25,18),tint(wood,-32))
        d.rectangle((7,2,24,16),wood,INK)
        d.rectangle((9,4,22,15),"#251e28")
        for x in (10,16):
            for y in (5,11):
                d.rectangle((x,y,x+4,y+3),"#8a4927")
                d.rectangle((x+1,y+1,x+4,y+3),"#db8538")
                d.line((x+2,y+1,x+4,y+1),"#ffdf84")
                d.point((x+3,y+2),"#ffe7a0")
        d.line((8,3,23,3),tint(wood,53))
        d.line((15,4,15,15),tint(wood,30))
        d.line((9,10,22,10),tint(wood,16))
        d.rectangle((5,16,26,18),INK)
        d.line((5,16,26,16),"#f1b566")
        d.line((6,17,25,17),wood)
        if biome == PLAINS:
            # Venezianas pintadas com ferragens e jardineira de barro.
            shutter = "#296365" if not alt else "#814435"
            for x in (1,23):
                d.rectangle((x,3,x+6,15),INK)
                d.rectangle((x+1,4,x+5,14),shutter)
                for y in range(4,15,3):
                    d.line((x+1,y,x+5,y),tint(shutter,42))
                d.point((x+2,13),"#ffce6d")
            d.rectangle((7,17,24,20),"#73361e")
            d.line((8,18,23,18),"#cb6941")
            for x in range(8,25,3):
                y = rng.randint(14,16)
                d.rectangle((x-1,y,x+1,16),"#3e572c")
                d.line((x-1,y,x,y),"#9dba42")
                d.point((x,y-1),"#bd2537" if alt else "#fff694")
        elif biome == SNOW:
            d.line((6,16,25,16),"#edffff",2)
            d.line((6,18,25,18),"#99bede")
            d.line((8,19,8,21),"#d2f5fa")
            if alt:
                d.line((9,5,21,14),"#533237")
                d.line((9,14,21,5),"#533237")
    if kind == "lamp":
        d.rectangle((14,7,17,15),INK)
        d.line((15,12,15,6),"#a46535",2)
        d.polygon([(10,7),(12,4),(19,4),(21,7),(19,11),(12,11)],INK)
        d.rectangle((12,6,19,9),"#d6521e")
        d.rectangle((13,5,18,8),"#ff9a22")
        d.rectangle((14,6,17,8),"#ffec8b")
        d.line((12,4,19,4),"#87472a")
        d.point((13,12),"#fc9d35")
    if biome == FOREST:
        if alt and kind == "plain":
            for start,end in ((5,24),(24,5)):
                d.line((start,2,end,16),INK,4)
                d.line((start,2,end,16),wood,3)
                d.line((start,1,end,15),tint(wood,37))
        for x in (4,24):
            foliage(d,x,0,rng.choice((4,6,10,14)),rng,"#f29264" if alt else "#efdc8a")
    elif biome == SNOW:
        if alt and kind == "plain":
            # Escudo pintado pendurado entre os troncos.
            d.ellipse((9,4,22,17),INK)
            d.ellipse((10,5,21,16),"#8e3235","#deb164")
            d.line((16,6,16,15),"#df9d52",2)
            d.ellipse((13,8,18,13),"#a1bfc9",INK)
            d.line((15,9,16,9),"#ffffff")
        for x in range(0,32,2):
            depth = rng.choice((1,1,2,3,4))
            d.line((x,depth,x+2,depth),"#7491b5")
            d.rectangle((x,0,x+1,depth-1),"#cfebf4")
        for x in (3,24):
            d.line((x,1,x,rng.randint(4,8)),"#e8ffff")
    elif biome == PLAINS:
        if kind == "plain" and alt:
            d.rectangle((9,1,21,11),"#27424c")
            d.polygon([(9,11),(15,16),(21,11)],"#27424c")
            d.polygon([(15,3),(19,7),(15,11),(11,7)],outline="#ffcf61")
            d.line((10,1,20,1),"#ecb44f")
        elif kind == "plain":
            for x in (8,15,22):
                d.rectangle((x,4,x+2,8),wood)
                d.line((x+1,5,x+1,7),INK)
        d.line((0,0,31,0),"#7e3b2a")
        d.line((0,1,31,1),"#cb653a")
    elif biome == DESERT and alt and kind == "plain":
        for r,c in [(7,"#a04b2d"),(6,"#ffd892"),(5,"#196772"),(3,"#ffd57c"),(2,"#8b3033")]:
            d.polygon([(16,10-r),(16+r,10),(16,10+r),(16-r,10)],c)
    return im


def rug(d, x, y, material):
    biome = material % 4
    textile = COLORS[material][5]
    thread = "#ffe0a0" if biome in (FOREST, DESERT) else "#fff5d2"
    trim = ("#d79843","#dc8d32","#84b4c9","#d7a14c")[biome]
    for k in range(-11,12,2):
        d.line((x-23,y+k,x+23,y+k),thread)
    for n,col in enumerate((INK,textile,trim,textile,tint(textile,-21),textile)):
        d.rectangle((x-20+n,y-12+n,x+20-n,y+12-n),col)
    for k in (-9,9):
        for j in range(-16,17,4):
            d.point((x+j,y+k),thread)
    if biome == DESERT:
        for u in (-11,0,11):
            for r,col in [(6,trim),(4,thread),(3,textile),(1,trim)]:
                d.polygon([(x+u,y-r),(x+u+r,y),(x+u,y+r),(x+u-r,y)],col)
    elif biome == SNOW:
        for i in (-12,0,12):
            for a,b in ((4,4),(4,-4),(0,6),(5,0)):
                d.line((x+i-a,y-b,x+i+a,y+b),thread)
            d.rectangle((x+i-1,y-1,x+i+1,y+1),trim)
    elif biome == PLAINS:
        for u in (-10,10):
            d.line((x+u,y-5,x+u,y+5),trim)
            for k in range(-3,5,3):
                for s in (-1,1):
                    d.line((x+u,y+k,x+u+s*3,y+k-2),thread)
        d.ellipse((x-4,y-4,x+4,y+4),trim,thread)
    else:
        for s in (-1,1):
            d.arc((x-13,y-9,x+13,y+6),0,180,trim)
            for u,v in [(6,4),(10,2),(13,-2)]:
                d.ellipse((x+s*u-1,y+v-3,x+s*u+1,y+v),thread)
        d.polygon([(x-3,y-2),(x,y-6),(x+3,y-2),(x,y+2)],trim,thread)


def carpet(im, x, y, material):
    """Tapete grande do salão: a barra e os motivos vêm do tapete comum."""
    small = Image.new("RGBA", (56, 32))
    rug(ImageDraw.Draw(small), 28, 16, material)
    motif = small.crop((15, 9, 42, 24))
    biome = material % 4
    textile = COLORS[material][5]
    thread = "#ffe0a0" if biome in (FOREST, DESERT) else "#fff5d2"
    trim = ("#d79843","#dc8d32","#84b4c9","#d7a14c")[biome]
    d = ImageDraw.Draw(im)
    rx, ry = 58, 27
    for k in range(-ry+1, ry, 2):
        d.line((x-rx-3,y+k,x+rx+3,y+k), thread)
    for n, col in enumerate((INK,textile,trim,trim,textile,tint(textile,-21),tint(textile,-21),trim,textile)):
        d.rectangle((x-rx+n,y-ry+n,x+rx-n,y+ry-n), col)
    for j in range(-rx+6, rx-4, 4):
        for k in (-ry+6, ry-6):
            d.point((x+j,y+k), thread)
    for k in range(-ry+10, ry-8, 4):
        for j in (-rx+6, rx-6):
            d.point((x+j,y+k), thread)
    for j in (-33, 0, 33):
        im.paste(motif, (x+j-13, y-7))
    for j in (-17, 17):
        for r, col in ((7,trim),(5,thread),(4,textile),(2,trim)):
            d.polygon([(x+j,y-r),(x+j+r,y),(x+j,y+r),(x+j-r,y)], col)


def room(w, h, material, rng, plan="", start=0):
    """Piso com tapetes e a sombra das paredes. `start` desloca a trama."""
    floor = COLORS[material][4]
    biome = material % 4
    im = Image.new("RGBA", (w,h))
    d = ImageDraw.Draw(im)
    # Lajes de calcário no deserto, ladrilhos de barro nas planícies,
    # tábuas largas na neve e assoalho de carvalho na floresta.
    dx,dy = [(32,8),(24,16),(40,12),(16,16)][biome]
    for i,y in enumerate(range(start,h,dy)):
        stagger = 0 if biome == PLAINS else (i%2)*dx//2
        for x in range(start-stagger,w,dx):
            a = max(start,x)
            shade = rng.randint(-9,8)
            end = x+dx-2
            d.rectangle((a,y,end+1,y+dy-1),tint(floor,-53))
            d.rectangle((a,y,end,y+dy-2),tint(floor,shade))
            d.line((a,y,end,y),tint(floor,shade+33))
            if biome in (DESERT, PLAINS):
                d.line((a,y+1,a,y+dy-2),tint(floor,shade+21))
                d.line((a+1,y+dy-2,end,y+dy-2),tint(floor,shade-23))
                for _ in range(16):
                    d.point((rng.randint(a,end),rng.randint(y+1,y+dy-3)),tint(floor,shade+rng.randint(-19,19)))
                if biome == PLAINS:
                    d.polygon([(x,y-3),(x+3,y),(x,y+3),(x-3,y)],"#75422e")
                    d.point((x,y),"#ffc78e")
                continue
            for _ in range(13):
                u, v = rng.randint(a,end), rng.randint(y+1,y+dy-2)
                d.line((u,v,min(u+rng.randint(1,9),end),v),tint(floor,shade+rng.randint(-17,16)))
            d.point((a+2,y+3),tint(floor,-44))
    if not plan:
        rug(d,w//2,64,material)
    elif plan == "inn":
        carpet(im,208,224,material)
    elif plan == "tavern":
        rug(d,152,190,material)
    elif plan == "stable":
        stalls(im,material,rng)
    elif plan == "jail":
        # Palha no chão das três celas.
        for x0, x1 in ((40, 126), (168, 254), (296, 350)):
            straw(d, (x0, 40, x1, 122), material, rng, 60)
    elif plan in CIVIC_RUGS:
        for kind, x, y in CIVIC_RUGS[plan]:
            if kind == "rug":
                rug(d, x, y, material)
            else:
                carpet(im, x, y, material)
    elif plan == "workshop":
        # Serragem e aparas pelo chão da oficina.
        for _ in range(90):
            x, y = rng.randint(40,w-42), rng.randint(36,h-38)
            tone = rng.choice(("#f0cf94","#dcb074","#fbe6b6"))
            d.line((x,y,x+rng.randint(0,2),y), tone)
            if rng.random() < .2:
                d.arc((x-2,y-2,x+2,y+1),20,300,tone)
    shade = Image.new("RGBA",im.size)
    d = ImageDraw.Draw(shade)
    for i in range(11):
        # Sombra das paredes norte e oeste.
        d.line((SIDE+BEAM+i,32+i,w,32+i),(30,10,24,90-8*i))
        d.line((SIDE+BEAM+i,33+i,SIDE+BEAM+i,h),(30,10,24,90-8*i))
    im.alpha_composite(shade)
    return im


def straw(d, box, material, rng, amount):
    base = STRAW[material % 4]
    for _ in range(amount):
        x, y = rng.randint(box[0],box[2]), rng.randint(box[1],box[3])
        dx, dy = rng.choice(((3,1),(4,0),(2,2),(-3,1),(1,3),(-2,2)))
        d.line((x,y,x+dx,y+dy),tint(base,rng.choice((-58,-34,-12,0,16))))


def rail(d, a, b, wood, height, boards, step=16):
    """Cerca de tábuas, do ponto `a` ao ponto `b`. De lado, só o topo aparece."""
    if not isinstance(wood, str):
        wood = "#%02x%02x%02x" % wood
    if a[0] == b[0]:
        x, top = a[0], a[1]-height
        d.rectangle((x-3,top,x,b[1]-height),INK)
        d.line((x-2,top,x-2,b[1]-height),tint(wood,30))
        d.line((x-1,top,x-1,b[1]-height),wood)
        d.rectangle((x-3,b[1]-height,x,b[1]),INK)
        d.rectangle((x-2,b[1]-height,x-1,b[1]-1),tint(wood,-8))
        for y in list(range(top,b[1]-height,step))+[b[1]-height]:
            d.rectangle((x-4,y-1,x+1,y+2),tint(wood,48),INK)
        return
    first, last = a[0], b[0]

    def pos(u, z):
        return (u,a[1]-z)
    for z in boards:
        for k,delta in enumerate((-44,-10,12,30)):
            d.line((pos(first,z+k),pos(last,z+k)),tint(wood,delta))
    for u in list(range(first,last,step))+[last]:
        for j in range(4):
            c = (INK,tint(wood,34),wood,INK)[j]
            d.line((pos(u-j,0),pos(u-j,height)),c)
        x,y = pos(u,height)
        d.rectangle((x-3,y-1,x,y+1),tint(wood,48),INK)


def stalls(im, material, rng):
    """Terra batida, três baias forradas de palha e o corredor varrido."""
    w,h = im.size
    d = ImageDraw.Draw(im)
    earth = EARTH[material % 4]
    d.rectangle((0,0,w-1,h-1),earth)
    for _ in range(900):
        x, y = rng.randint(26,w-4), rng.randint(26,h-3)
        d.line((x,y,x+rng.randint(0,4),y),tint(earth,rng.randint(-20,16)))
    for x in (64,128,192):
        d.ellipse((x-27,40,x+27,92),tint(STRAW[material % 4],-46))
        straw(d,(x-28,38,x+25,92),material,rng,230)
    straw(d,(34,98,w-40,h-38),material,rng,60)
    # Marcas de casco no corredor.
    for _ in range(16):
        x, y = rng.randint(40,w-46), rng.randint(104,h-42)
        d.arc((x,y,x+4,y+5),160,20,tint(earth,-42))
    wood = COLORS[material][2]
    for x in (64,128,192):
        # Manjedoura encostada na parede do fundo.
        d.rectangle((x-17,34,x+13,43),INK)
        d.rectangle((x-16,35,x+12,42),tint(wood,8))
        d.line((x-16,35,x+12,35),tint(wood,52))
        for _ in range(26):
            u = rng.randint(x-15,x+9)
            d.line((u,rng.randint(33,37),u+2,rng.randint(33,38)),tint(STRAW[material % 4],rng.choice((-40,-10,14))))
    for x in (97,161):
        rail(d,(x,48),(x,96),tint(wood,14),15,(4,10),28)


def stable_pieces(material):
    """Meia-porta das baias, monte de feno, cocho, cavalete de selas, fardo."""
    rng = Random(911+material)
    wood = COLORS[material][2]
    hay = STRAW[material % 4]
    out = {}
    gate = Image.new("RGBA",(256,32))
    d = ImageDraw.Draw(gate)
    for a in (34,98,162):
        rail(d,(a,31),(a+60,31),tint(wood,26),13,(2,8),20)
    out["gate"] = gate
    pile = Image.new("RGBA",(64,48))
    d = ImageDraw.Draw(pile)
    d.ellipse((8,34,60,47),(30,18,30,84))
    d.polygon([(6,42),(11,28),(20,18),(31,12),(42,17),(51,28),(57,42),(48,45),(16,45)],INK)
    d.polygon([(8,41),(13,28),(21,19),(31,14),(41,19),(49,29),(55,41),(47,44),(17,44)],tint(hay,-26))
    for _ in range(230):
        x, y = rng.randint(9,53), rng.randint(15,43)
        if pile.getpixel((x,y))[3] and pile.getpixel((x,y))[:3] != ImageColor.getrgb(INK):
            light = 26 if x+y < 50 else (-8 if x+y < 76 else -44)
            d.line((x,y,min(x+rng.randint(-2,3),55),min(y+rng.randint(1,3),44)),tint(hay,light+rng.randint(-16,14)))
    d.line((41,4,33,26),INK,3)
    d.line((41,4,33,26),tint(wood,30))
    for k in (-3,0,3):
        d.line((33+k,26,31+k,33),"#6f7480")
    out["hay"] = pile
    trough = Image.new("RGBA",(64,48))
    d = ImageDraw.Draw(trough)
    d.ellipse((6,36,62,47),(30,18,30,84))
    d.rectangle((4,24,59,43),INK)
    d.rectangle((5,25,58,33),tint(wood,34))
    d.rectangle((8,27,55,32),"#1f4a66")
    d.rectangle((9,28,54,31),"#3f8fb4" if material % 4 != SNOW else "#8fc6e0")
    for x in (14,30,43):
        d.line((x,29,x+7,29),"#bfe9f4")
    d.rectangle((5,34,58,42),wood)
    d.line((5,34,58,34),tint(wood,48))
    for x in (17,31,45):
        d.line((x,35,x,42),tint(wood,-34))
    for x in (6,54):
        d.rectangle((x,33,x+3,42),"#565c68")
        d.point((x+1,35),"#c4cbd4")
    out["trough"] = trough
    rack = Image.new("RGBA",(64,48))
    d = ImageDraw.Draw(rack)
    d.ellipse((8,37,60,47),(30,18,30,84))
    for x in (13,49):
        d.line((x,20,x-4,43),INK,4)
        d.line((x,20,x+4,43),INK,4)
        d.line((x,20,x-4,42),tint(wood,18),2)
        d.line((x,20,x+4,42),tint(wood,-8),2)
    d.rectangle((9,17,54,22),INK)
    d.rectangle((10,18,53,21),tint(wood,20))
    d.line((10,18,53,18),tint(wood,58))
    textile = COLORS[material][5]
    for x in (15,34):
        d.polygon([(x-1,12),(x+3,9),(x+11,10),(x+16,7),(x+17,14),(x+14,29),(x+2,29)],INK)
        d.polygon([(x+2,16),(x+14,16),(x+13,28),(x+3,28)],textile)
        d.line((x+3,26,x+13,26),"#ecc067")
        d.polygon([(x,13),(x+4,10),(x+11,11),(x+15,9),(x+15,15),(x+10,20),(x+4,19)],"#7b4527")
        d.line((x+2,12,x+11,12),"#c5814b")
    out["rack"] = rack
    bale = Image.new("RGBA",(64,48))
    d = ImageDraw.Draw(bale)
    d.ellipse((12,37,60,47),(30,18,30,84))
    for x,y in ((12,26),(33,27),(22,12)):
        d.rectangle((x,y,x+21,y+17),INK)
        d.rectangle((x+1,y+1,x+20,y+6),tint(hay,14))
        d.rectangle((x+1,y+7,x+20,y+16),tint(hay,-34))
        for _ in range(34):
            u,v = rng.randint(x+1,x+17),rng.randint(y+1,y+16)
            d.line((u,v,u+3,v),tint(hay,(20 if v < y+7 else -28)+rng.randint(-14,14)))
        for u in (x+6,x+15):
            d.line((u,y+1,u,y+16),"#7a4c2a")
    out["bale"] = bale
    return out


def coping(d, x, y, side, material, rng):
    """Topo entre dois pilares: 26 px de comprimento."""
    biome = material % 4
    light = COLORS[material][1]

    def pos(u,v):
        return (x+v,y+u) if side else (x+u,y+v)

    if biome == PLAINS:
        for u in range(26):
            delta = (-58,22,33,5,-12,-32)[u%6]
            d.line((pos(u,0),pos(u,BEAM-2)),tint(light,delta))
            d.point(pos(u,BEAM//2),tint(light,delta-24))
            d.point(pos(u,BEAM-1),tint(light,delta-35))
    elif biome == DESERT:
        for u in (0,9,18):
            d.line((pos(u,0),pos(u,BEAM-1)),tint(light,-74))
            d.line((pos(u+1,1),pos(u+1,BEAM-2)),tint(light,33))
        d.line((pos(0,BEAM-2),pos(25,BEAM-2)),"#229292")
    elif biome == SNOW:
        for u in range(26):
            d.line((pos(u,0),pos(u,BEAM-2)),light)
            d.point(pos(u,rng.choice((BEAM-3,BEAM-2))),"#c2e5fa")
            d.point(pos(u,BEAM-1),"#99b7dc")
    else:
        for _ in range(BEAM):
            u,v = rng.randint(0,17),rng.randint(1,BEAM-2)
            d.line((pos(u,v),pos(u+6,v)),tint(light,rng.choice((-23,14))))


def cap(d, x, y, material, w=BEAM, h=BEAM):
    """Topo de um pilar."""
    wood = COLORS[material][2]
    biome = material % 4
    r,b = x+w-1,y+h-1
    d.rectangle((x,y,r,b),wood)
    d.line((x,y,r,y),tint(wood,47))
    d.line((x,y+1,x,b),tint(wood,18))
    d.rectangle((x+w//2-1,y+h//2-1,x+w//2,y+h//2),tint(wood,-21))
    if biome == SNOW:
        d.rectangle((x,y,r,b-2),"#edffff")
        d.line((x+1,b-1,r-1,b-1),"#bfdef5")
    elif biome == DESERT:
        d.rectangle((x+1,y+1,r-1,b-1),"#ffe299")
        d.rectangle((x+2,y+2,r-2,b-2),"#155362")


def post(d, x, y, material, w=BEAM):
    """Face de um pilar, da viga ao chão."""
    wood = COLORS[material][2]
    d.rectangle((x,y,x+w-1,y+HEIGHT-1),wood)
    for j,c in ((0,INK),(1,tint(wood,28)),(w-3,tint(wood,-5)),(w-2,tint(wood,-17)),(w-1,INK)):
        d.line((x+j,y,x+j,y+HEIGHT-1),c)


def edge_color(material, j):
    surface,light,wood = COLORS[material][:3]
    return {0: tint(surface,-41), BEAM//2-1: tint(light,-9), BEAM-1: tint(wood,-10)}.get(j,light)


def facade(im, row, x0, x1, material, rng, kinds, gaps=(), ends=(True,True)):
    """Parede ao longo da fileira `row`, de `x0` a `x1`, com pilares nas
    divisas das células. `kinds(coluna)` escolhe o painel, `gaps` são os vãos
    e `ends` diz se cada ponta tem pilar."""
    strip = Image.new("RGBA",(im.width,32))
    d = ImageDraw.Draw(strip)
    for c in range(x0//32,(x1-1)//32+1):
        strip.paste(panel(material,kinds(c),rng),(32*c,BEAM))
    for j in range(BEAM):
        d.line((0,j,im.width,j),edge_color(material,j))
    for c in range(x0//32,(x1-1)//32+1):
        coping(d,32*c+3,0,False,material,rng)
    joints = [32*c-3 for c in range(x0//32+1,(x1-1)//32+1)]
    for x,w in [(x,6) for x in joints if x0 < x < x1-BEAM]+[(x,BEAM) for x,on in zip((x0,x1-BEAM),ends) if on]:
        post(d,x,BEAM,material,w)
        cap(d,x,0,material,w)
    y = row*32
    start = x0
    for gap in sorted(gaps)+[None]:
        stop = x1 if gap is None else gap*32+3
        if gap is None or gap-1 not in gaps:
            im.paste(strip.crop((start,0,stop,32)),(start,y))
        start = 0 if gap is None else gap*32+29


def ridge(im, column, y0, y1, material, rng, end=False):
    """Parede vista de topo, de `y0` a `y1`. Com `end`, termina num vão e
    mostra a face do último pilar."""
    d = ImageDraw.Draw(im)
    x = column*32+SIDE
    last = y1-HEIGHT if end else y1
    if last > y0:
        strip = Image.new("RGBA",(BEAM,y1-y0+64))
        s = ImageDraw.Draw(strip)
        for j in range(BEAM):
            s.line((j,0,j,strip.height),edge_color(material,j))
        for y in range(0,strip.height-32,32):
            coping(s,0,y+3,True,material,rng)
        for y in range(32,strip.height-32,32):
            cap(s,0,y-3,material,h=6)
        im.paste(strip.crop((0,0,BEAM,last-y0)),(x,y0))
        cap(d,x,y0,material)
    if end:
        cap(d,x,max(y0,last-BEAM),material)
        post(d,x,last,material)


def lantern(d, x, y, material):
    wood = COLORS[material][2]
    d.rectangle((x-3,y-4,x+3,y+4),INK)
    d.rectangle((x-2,y-3,x+2,y+3),wood)
    d.rectangle((x-2,y-2,x+2,y+1),"#ef7625")
    d.rectangle((x-1,y-2,x+1,y),"#fff3a4")


def side_door(d, x, y, west, material):
    """Entrada numa parede vista de topo. Ali a soleira se confunde com a
    parede: degrau na rua, tapete no vão e folha aberta mostram a passagem."""
    _,_,wood,stone,_,cloth = COLORS[material]

    def box(u0, v0, u1, v1, color):
        # u cresce da rua para dentro de casa.
        a,b = (x+u0,x+u1) if west else (x+31-u1,x+31-u0)
        d.rectangle((a,y+v0,b,y+v1),color)

    # Degrau de pedra, do lado de fora da parede.
    box(1,1,SIDE-1,30,tint(stone,-55))
    for v in (2,12,21):
        box(2,v,SIDE-2,v+8,tint(stone,34))
        box(2,v,SIDE-2,v,tint(stone,62))
    box(SIDE-1,0,SIDE-1,31,INK)
    # Tapete do degrau ao cômodo.
    box(4,6,30,26,INK)
    box(5,7,29,25,cloth)
    box(5,7,29,7,tint(cloth,34))
    box(7,9,27,9,"#f0c868")
    box(7,23,27,23,"#f0c868")
    for u in range(9,27,6):
        box(u,15,u+2,17,"#f0c868")
        box(u+1,16,u+1,16,tint(cloth,-20))
    for v in range(7,26,2):
        box(3,v,3,v,"#f6e3b0")
        box(31,v,31,v,"#f6e3b0")
    # Folha aberta para a rua, presa ao batente de cima.
    top = 2-HEIGHT
    box(0,top,SIDE-1,2,INK)
    box(1,top+1,SIDE-1,1,tint(cloth,18))
    for u in (4,8):
        box(u,top+1,u,1,tint(cloth,-24))
    box(1,top+1,SIDE-1,top+1,tint(cloth,60))
    for v in (top+5,-4):
        box(1,v,SIDE-1,v+1,tint(wood,-38))
    box(2,top+11,3,top+12,"#ffd66c")


def house(width, height, door, material, plan="", inner=(), span=1, paint=None):
    """Planta inteira. `span` é a largura da porta em células e `paint` pinta
    o piso antes das paredes."""
    stone = COLORS[material][3]
    rng = Random(183+material*27+width)
    w,h = width*32,height*32
    im = room(w,h,material,rng,plan)
    if paint:
        paint(im)
    wing = height == 6 and not plan

    for axis, line, first, last, gaps in inner:
        # Sombra da divisória no piso à direita ou abaixo dela.
        shade = Image.new("RGBA",im.size)
        dark = ImageDraw.Draw(shade)
        for k in range(9):
            tone = (30,10,24,84-9*k)
            if axis == "y":
                x = line*32+SIDE+BEAM+k
                dark.line((x,first*32,x,last*32+31),tone)
                continue
            for c in range(first,last+1):
                if c not in gaps:
                    a = c*32+(SIDE if c == first > 1 else 0)
                    b = c*32+(SIDE+BEAM if c == last < width-2 else 32)
                    dark.line((a,line*32+32+k,b-1,line*32+32+k),tone)
        im.alpha_composite(shade)

    # Fora das paredes leste e oeste aparece a rua.
    d = ImageDraw.Draw(im)
    left, right = SIDE, w-32+SIDE+BEAM
    d.rectangle((0,0,left-1,h),(0,0,0,0))
    d.rectangle((right,0,w,h),(0,0,0,0))
    if wing:
        d.rectangle((0,128,64+SIDE-1,h),(0,0,0,0))

    def outer(north):
        def kind(c):
            if c in (0,width-1) or wing and c == 2:
                return "corner"
            if c == 1 and north:
                return "lamp"
            return "plain" if c%2 else "window"
        return kind

    doors = [door[0]+i for i in range(span)] if door[1] in (0,height-1) else []

    def side(column, top, bottom):
        """Parede leste ou oeste entre duas fileiras de parede."""
        if door[0] != column or doors:
            ridge(im,column,top*32,bottom*32,material,rng)
            return
        if door[1]-1 > top:
            ridge(im,column,top*32,door[1]*32,material,rng,True)
        if door[1]+1 < bottom:
            ridge(im,column,door[1]*32+32,bottom*32,material,rng)

    facade(im,0,left,right,material,rng,outer(True),doors if door[1] == 0 else ())
    side(0,0,3 if wing else height-1)
    side(width-1,0,height-1)
    for axis, line, first, last, gaps in inner:
        if axis == "x":
            a = SIDE+BEAM if first == 1 else first*32+SIDE
            b = w-32+SIDE if last == width-2 else last*32+SIDE+BEAM
            facade(im,line,a,b,material,rng,
                lambda c: "lamp" if c+1 in gaps else "plain" if first <= c <= last else "corner",
                gaps,(first > 1,last < width-2))
    for axis, line, first, last, gaps in inner:
        if axis == "y":
            ridge(im,line,first*32-32,last*32+32,material,rng)
    if wing:
        facade(im,3,left,64+SIDE+BEAM,material,rng,outer(False))
        ridge(im,2,96,160,material,rng)
    facade(im,height-1,64+SIDE if wing else left,right,material,rng,outer(False),doors if door[1] else ())

    # Soleira de pedra na linha da parede e um lampião de cada lado do vão.
    d = ImageDraw.Draw(im)
    x,y = door[0]*32,door[1]*32
    if doors:
        for j,delta in enumerate((92,67,59,50,-28,-49)):
            d.line((x+3,y+26+j,x+32*span-4,y+26+j),tint(stone,delta))
        for u in (x-1,x+32*span):
            lantern(d,u,y+14,material)
    else:
        side_door(d,x,y,door[0] == 0,material)
        lantern(d,x+15,y-14,material)
        lantern(d,x+15,y+37,material)
    return im


def solid_rows(sprite, name):
    """Nenhuma fileira pode deixar o tile de baixo aparecer entre os painéis."""
    alpha = sprite.getchannel("A")
    for y in range(sprite.height):
        strip = alpha.crop((0,y,sprite.width,y+1))
        bounds = strip.getbbox()
        if not bounds or strip.crop(bounds).getextrema() != (255,255):
            raise ValueError(f"Fresta em {name}, linha {y}")


def build_large():
    atlas = Image.new("RGBA",(LARGE_WIDTH,LARGE_ROW*len(COLORS)))
    for j in range(len(COLORS)):
        for plan,(width,height,door,x,inner) in LARGE.items():
            sprite = house(width,height,door,j,plan,inner)
            solid_rows(sprite,f"{plan}, material {j}")
            atlas.paste(sprite,(x,LARGE_ROW*j))
        for name,piece in stable_pieces(j).items():
            x,y,_,_ = STABLE_ROWS[name]
            atlas.paste(piece,(STABLE_X+x,LARGE_ROW*j+y))
    atlas.save(LARGE_OUT)


def build_civic():
    width = sum(p[0] for p in CIVIC.values())*32
    atlas = Image.new("RGBA",(width,CIVIC_ROW*4))
    for j in range(4):
        x = 0
        for plan,(w,h,door,inner) in CIVIC.items():
            sprite = house(w,h,door,j,plan,inner)
            solid_rows(sprite,f"{plan}, material {j}")
            atlas.paste(sprite,(x,CIVIC_ROW*j))
            x += w*32
    atlas.save(CIVIC_OUT)


def main():
    atlas = Image.new("RGBA",(192*len(PLANS),192*len(COLORS)))
    for j in range(len(COLORS)):
        for i,(width,height,door) in enumerate(PLANS):
            sprite = house(width,height,door,j)
            solid_rows(sprite,f"planta {i}, material {j}")
            atlas.paste(sprite,(192*i,192*j))
    # Na área livre sob a primeira planta, lajes de acesso (N, L, S, O).
    step = Image.new("RGBA",(32,32))
    d = ImageDraw.Draw(step)
    for x,y,w in [(3,25,12),(16,25,12),(8,19,14),(17,12,9),(6,9,10)]:
        d.rounded_rectangle((x,y+1,x+w,y+6),2,(36,24,26,122))
        d.rounded_rectangle((x,y,x+w-1,y+5),1,"#65584a")
        d.rounded_rectangle((x,y,x+w-2,y+3),1,"#b4a17c")
        d.line((x+1,y,x+w-3,y),"#e5cea4")
        d.point((x+3,y+2),"#887763")
    for i in range(4):
        atlas.paste(step.rotate(-90*i),(i*32,128))
    atlas.save(OUT)
    build_large()
    build_civic()


if __name__ == "__main__":
    main()
