"""Arquitetura em pixel art. Rodar py tools/build_architecture.py e reimportar no Godot.
A câmera e os eixos seguem build_houses: um ponto (x,y,z) aparece em (x-z,y-z).
"""
from pathlib import Path
from random import Random
from PIL import Image, ImageDraw
from build_houses import foliage, tint

OUT = Path(__file__).resolve().parents[1] / "assets/tiles"
# Pedra, coroamento, madeira, esmalte, luz e sombra. Índices de architecture.gd.
PALETTES = [
    "93836b d6bb87 804429 426437 eecd65 392933", # floresta
    "cf8447 ffd484 88402b 168182 ffe59c 502833", # deserto
    "677895 dbf6ff 6c3e35 375887 b4f6ff 282841", # neve
    "aa8e78 d96841 764330 2a5882 ffd56f 412c3b", # planície
    "697385 bbd8e0 564453 434e66 97cddd 292635", # Valgelo
    "525064 867c85 654546 573656 ffc267 201c2b", # cripta
    "625351 927c67 70452d 527171 f9c568 281e2c", # caverna
    "546043 879157 754328 397350 d7f766 182433", # raízes
    "755949 a58059 965331 485462 ffae3c 261b27", # mina
    "625870 9a897e 573744 712950 82efd1 262036", # catacumbas
    "91664c b48c60 7f4328 973e34 ffd585 372630", # forte
    "697987 c9c1a2 704736 2b7685 ffc562 243148", # farol
    "b16a3e f4b85d 884629 117a84 ffe079 482535", # tumba
    "ab6743 d99854 744135 9e4435 ffcd6b 492630", # ninho
    "506688 a1d9ee 473d54 31518e 86f7ff 1b2346", # cripta de gelo
    "5c7099 cceffa 574859 435489 b5ffff 21294c", # wyrm
    "493447 7b4a52 662834 ae3521 ff8835 190f26", # coração
    "3f354e 715572 552e4e 942948 ff6271 191329", # abismo
]
P = [[f'#{s}' for s in line.split()] for line in PALETTES]
ICE = (2,4,14,15)
ROCK = (4,6,7,13,15,16,17)
def canvas(n=32):
    im = Image.new("RGBA",(n,n))
    return im, ImageDraw.Draw(im)

def diamond(d,x,y,r,fill,edge=None):
    d.polygon([(x-r,y),(x,y-r),(x+r,y),(x,y+r)],fill,edge)

def shard(d,x,y,h,c):
    d.polygon([(x-4,y),(x-3,y-h+4),(x,y-h),(x+4,y-3),(x+3,y)],tint(c,-55),"#292644")
    d.polygon([(x-2,y-2),(x-2,y-h+5),(x,y-h+2),(x+1,y-5)],c)
    d.line((x,y-h+2,x+1,y-5),tint(c,55))

def masonry(k,alt,top=False):
    stone,cap,wood,cloth,light,ink=P[k]
    rng=Random(k*100+alt+top*40)
    im,d=canvas()
    base = cap if top else stone
    if top and k>=5:
        base = '#393040' if k==16 else stone
    d.rectangle((0,0,31,31),ink)
    if k in ROCK:
        for y in range(-5,36,9):
            for x in range(-8,38,12):
                x += rng.randint(-4,3)
                y0 = y+rng.randint(-2,1)
                shade=rng.randint(-19,17)
                d.polygon([(x,y0+5),(x+3,y0),(x+12,y0+1),(x+15,y0+8),(x+5,y0+12),(x,y0+9)],tint(base,shade),tint(base,-39))
                d.line((x+1,y0+5,x+4,y0+1,x+11,y0+2),tint(base,shade+20))
                d.line((x+9,y0+5,x+6,y0+7),tint(base,shade-11))
    else:
        dy=8 if not top else 16
        for y in range(0,32,dy):
            for x in range(-((y//dy)%2)*8,32,16):
                v=rng.randrange(-11,11)
                d.rectangle((x,y,x+14,y+dy-2),tint(base,v))
                d.line((x,y+dy-2,x+14,y+dy-2),tint(base,v-29))
                d.line((x,y+dy-3,x,y,x+13,y),tint(base,v+27))
                for _ in range(10):
                    a,b=x+rng.randint(1,13),y+rng.randint(1,dy-3)
                    d.line((a,b,a+1,b),tint(base,v+rng.randint(-23,15)))
    if top:
        if k>=5:
            # O topo da rocha fica na penumbra.
            im=Image.alpha_composite(im,Image.new("RGBA",im.size,(12,10,25,133)))
        return im
    for y,col in enumerate([ink,tint(cap,17),cap,tint(stone,-35),ink]):
        d.line((0,y,31,y),col)
    d.line((0,18,31,18),tint(stone,-38))
    d.line((0,19,31,19),ink)
    if k in (0,7):
        for x in (4,22): foliage(d,x,2,4+4*alt,rng,light)
    if k in (1,12):
        d.rectangle((0,2,31,5),cloth)
        for x in range(3,32,8): diamond(d,x,4,2,light,ink)
        d.line((0,16,31,16),cap)
    if k in ICE:
        for x in range(0,32,2):
            n=rng.randint(3,6)
            d.line((x,n,x+1,n),'#90aecf')
            d.rectangle((x,0,x+1,n-1),cap)
            if rng.random()<.22: d.line((x,1,x,n+4),'#e6ffff')
    if k in (8,10):
        if k==10:
            for x in range(0,32,6):
                d.rectangle((x,3,x+5,18),wood,ink)
                d.line((x+1,4,x+1,17),tint(wood,35))
        for x in (3,26):
            d.rectangle((x-2,1,x+2,19),wood,ink)
            d.line((x-1,2,x-1,17),tint(wood,43))
            d.rectangle((x-2,14,x+2,16),cloth,ink)
        d.rectangle((0,0,31,3),wood)
        d.line((0,0,31,0),tint(wood,47))
    if (alt and k in (5,9,11,14)) or (alt and k in (0,1,2,3,10,12)):
        for r,c in [(6,ink),(5,cap),(4,ink)]:
            d.rectangle((16-r,10,16+r,17),c)
            d.pieslice((16-r,10-r,16+r,10+r),180,360,c)
        if k in (5,9):
            d.ellipse((13,9,19,14),'#cbc4a1')
            d.rectangle((14,13,18,15),'#a39276')
            for x in (14,17): d.rectangle((x,11,x+1,12),ink)
            d.point((16,14),ink)
        else:
            d.rectangle((14,9,18,15),cloth)
            diamond(d,16,12,2,light)
            d.line((12,17,20,17),cap)
    if k in (16,17):
        a=7+alt*12
        pts=[(a,0),(a-3,6),(a+2,9),(a-2,14),(a,19)]
        d.line(pts,ink,4)
        d.line(pts,cloth,2)
        d.line(pts[:3],light)
    if k==13:
        for x,y in ((7,7),(12,11),(7,15)): diamond(d,x,y,4,ink,cap)
    if k==6 and alt:
        for x in (8,14,17,22): d.polygon([(x-2,3),(x,11-x%5),(x+3,3)],cap)
    return im

def surface(k,alt,fence=False):
    if fence:
        _,cap,wood,cloth,light,ink=P[k]
        im,d=canvas()
        for y in (5,12):
            for j,c in enumerate([ink,tint(wood,48),wood,ink]):
                d.line((0,y+j,31,y+j),c)
        for x in (4,20):
            d.polygon([(x-2,18),(x-2,5),(x+1,1),(x+4,5),(x+4,18)],wood,ink)
            d.line((x-1,5,x-1,16),tint(wood,39))
            d.line((x-1,6,x+3,6),cap)
            d.point((x+1,13),light)
        return im
    return masonry(k,alt)

def rock_cell(k,mask,face,top,occupied):
    """Observa um único volume nos dois lados da fronteira chão/parede.
    Os quatro bits informam quais quadrantes têm rocha sob o raio. A
    coordenada (32,32) é sempre o mesmo vértice nas quatro células.
    """
    im,d=canvas()
    stone,cap,wood,cloth,light,ink=P[k]
    height=14
    def solid(a,b):
        if a<32 and b<32: return occupied
        return bool(mask & (4 if a>=32 and b>=32 else 2 if a>=32 else 1))
    for y in range(32):
        for x in range(32):
            for z in range(height,-1,-1):
                a,b=x+z,y+z
                if not solid(a,b):
                    continue
                if z==height:
                    c=top.getpixel((x,y))
                    # Distância à borda do volume no plano superior. Incluir
                    # o quadrante diagonal fecha também as quinas côncavas.
                    dx=31-a if a<32 else a-32
                    dy=31-b if b<32 else b-32
                    edge=20
                    if not solid(63-a,b): edge=dx
                    if not solid(a,63-b): edge=min(edge,dy)
                    if not solid(63-a,63-b): edge=min(edge,max(dx,dy))
                    if edge<5:
                        c=[ink,tint(cap,28),cap,tint(cap,-24),tint(stone,-40)][edge]
                        if edge in (2,3) and k in (1,12): c=cloth
                        if k in ROCK and edge==3 and (a+b)%7<3: c=stone
                else:
                    side=not solid(a+1,b)
                    u=((b if side else a)-10)%32
                    c=face.getpixel((u,round((height-1-z)*19/(height-1))))
                    if side: c=tuple(int(v*.75) for v in c[:3])
                    if a==32 or b==32:
                        c=ink
                d.point((x,y),c)
                break
    return im

def tile(k,mask,alt,kind,face,top):
    # Visibilidade por raio do píxel em direção ao topo. Um quadrado sólido
    # representa rocha, duas faixas ligadas no pilar representam a muralha.
    if kind=="mass": return rock_cell(k,mask,face,top,True)
    fence = kind=='fence'
    im,d=canvas()
    stone,cap,wood,cloth,light,ink=P[k]
    h=14 if fence else 20
    def solid(x,y):
        a,b=(17,21) if fence else (20,31)
        return ((a<=x<=b and (0 if mask&1 else a)<=y<=(60 if mask&4 else b))
             or (a<=y<=b and (0 if mask&8 else a)<=x<=(60 if mask&2 else b)))
    for y in range(32):
        for x in range(32):
            for z in range(h,-1,-1):
                a,b=x+z,y+z
                if not solid(a,b): continue
                if z==h:
                    if fence: break
                    c=top.getpixel((x,y))
                    if not solid(a+1,b) or not solid(a,b+1): c=ink
                    elif not solid(a+2,b) or not solid(a,b+2): c=tint(cap,25)
                    elif ((x%8==0 and y<11) or (y%8==0 and x<11)): c=tint(stone,-37)
                else:
                    side=not solid(a+1,b)
                    c=face.getpixel((((b if side else a)-(0 if fence else 10))%32, h-1-z+(4 if fence else 0)))
                    if side: c=tuple(int(v*.75) for v in c[:3])+(c[3],)
                d.point((x,y),c)
                break
    if fence:
        # O remate no cruzamento fixa as duas travessas.
        for i,col in enumerate([ink,tint(wood,40),wood,wood,ink]):
            d.line((4+i,5,18+i,19),col)
        d.rectangle((3,3,8,8),cap,ink)
        d.point((5,5),light)
    return im

def dock(k,mask):
    im,d=canvas()
    _,cap,wood,cloth,light,ink=P[k]
    rng=Random(k*80+mask)
    for x in range(0,32,8):
        d.rectangle((x,0,x+7,31),wood)
        d.line((x,0,x,31),ink)
        d.line((x+1,0,x+1,31),tint(wood,46))
        for _ in range(10):
            a,b=x+rng.randrange(2,7),rng.randrange(32)
            d.line((a,b,a,b+rng.randint(1,6)),tint(wood,rng.choice([-21,25])))
        for y in (4,27): d.point((x+4,y),ink)
    for i in range(4):
        if not (mask & (1<<i)): continue
        trim,t=canvas()
        t.rectangle((0,0,31,4),wood,ink)
        t.line((0,1,31,1),cap)
        t.rectangle((10,0,18,7),ink)
        t.rectangle((11,1,17,5),tint(wood,28),cap)
        t.line((12,3,16,3),wood)
        im.alpha_composite(trim.rotate(-90*i))
    return im

def dock_edge(k,side):
    # Face externa do cais, alinhada com a direção das vigas de amarração.
    im,d=canvas()
    _,cap,wood,_,_,ink=P[k]
    for i in range(8):
        d.line((0,i,31,i),[ink,wood,tint(wood,-12),tint(wood,-28),ink,
                            (11,10,28,123),(11,10,28,88),(11,10,28,48)][i])
    for x in (4,20):
        d.polygon([(x,0),(x+6,0),(x+11,9),(x+5,9)],wood,ink)
        d.line((x+2,1,x+6,8),tint(wood,47))
        d.line((x+4,5,x+9,5),cap)
        d.line((x+6,10,x+10,10),(163,225,224,142))
    return im if side==2 else im.transpose(Image.Transpose.TRANSPOSE)

def barrel(k):
    """Aros elípticos acompanham a barriga do tonel, com luz da esquerda."""
    im,d=canvas(64)
    oak=('#af6332','#c67837','#936040','#a85b2c','#88533b')[k%5]
    ink='#24151b'
    rng=Random(211+k)
    d.ellipse((19,46,49,57),(16,8,19,88))
    d.ellipse((21,47,46,56),(12,6,15,126))
    # Aduelas com raios diferentes na borda, no bojo e no pé.
    for y in range(22):
        r=10+int(2.4*(1-((y-10)/11)**2))
        cx=30+y//6
        for dx in range(-r,r+1):
            u=dx/r
            py=29+y+round(4*(1-u*u)**.5)
            t=round(u*11)
            v=round(42-85*(u+.32)**2)-max(0,y-15)*5
            if t in (-9,-6,-2,3,7,10): v-=43
            elif t in (-8,-5,-1,4,8): v+=18
            v+=rng.randint(-7,5)
            c=ink if abs(dx)==r or y==21 else tint(oak,v)
            d.line((cx+dx,py-1,cx+dx,py),c)
    # Aro de ferro escovado e rebites claros no lado iluminado.
    for y,r in ((32,12),(44,13),(49,11)):
        cx=30+(y-29)//6
        for x in range(-r,r+1):
            v=round(4*(1-(x/r)**2)**.5)
            shade=round(18-50*(x/r+.28)**2)
            for j,c in enumerate((ink,tint('#9da8ac',shade),tint('#626273',shade),ink)):
                d.point((cx+x,y+v+j),c)
        for a in (-8,-3,5,9):
            v=round(4*(1-(a/r)**2)**.5)
            d.point((cx+a,y+v+1),'#f9e4ac')
            d.point((cx+a,y+v+2),'#504047')
    for y,c in ((31,ink),(30,'#646172'),(29,'#c4b6a0')):
        d.ellipse((18,y-6,42,y+6),c,ink)
    d.ellipse((20,24,40,34),tint(oak,22),ink)
    d.arc((21,25,39,33),180,357,tint(oak,-49),2)
    d.arc((21,25,39,33),10,150,'#e6a258')
    for x,h in ((25,2),(30,3),(35,2)):
        d.line((x-1,29-h,x+1,29+h),tint(oak,-47))
        d.line((x,29-h,x+2,29+h),tint(oak,45))
    d.ellipse((31,27,35,30),ink)
    d.rectangle((32,27,34,28),'#c39050')
    d.point((33,27),'#ffda83')
    return im

def chest(k,opened):
    """Baú de tampa abaulada, cintas de latão, cantoneiras e fechadura."""
    im,d=canvas(64)
    ink='#231420'
    wood=('#934124','#a94622','#824332','#904021','#753e31')[k%5]
    brass='#edac3f' if k not in ICE else '#dcb577'
    gold='#fff3ad'
    dark='#8e4822'
    gem=('#e4432d','#2ce5c1','#71dfff','#63bfff','#b2d2ff')[k%5]
    d.ellipse((16,43,53,57),(19,9,23,86))
    d.ellipse((19,45,50,56),(13,8,20,115))
    # Corpo e lateral em sombra.
    d.polygon([(17,42),(24,35),(47,35),(49,48),(44,54),(19,54)],ink)
    d.polygon([(41,42),(47,36),(48,47),(43,52)],tint(wood,-37))
    for j in range(10):
        x=18+j//6
        c=tint(wood,[19,-6,-18,-44,21,0,-15,-39,-22,-34][j])
        d.line((x,43+j,x+23,43+j),c)
    for x in (20,38):
        d.polygon([(x-1,42),(x+3,42),(x+5,53),(x+1,53)],ink)
        d.line((x,43,x+2,52),dark,3)
        d.line((x,43,x+2,52),brass,2)
        d.point((x+1,47),gold)
    d.line((20,53,43,53,48,48),dark)
    for x in (19,38):
        d.rectangle((x,50,x+5,54),ink)
        d.rectangle((x+1,51,x+4,53),brass)
        d.line((x+1,51,x+3,51),gold)
        d.point((x+3,52),dark)
    if opened:
        d.polygon([(14,24),(38,24),(45,29),(47,37),(21,38),(16,34)],wood,ink)
        d.polygon([(16,26),(37,26),(43,35),(21,35)],'#431f26',brass)
        d.line((18,27,36,27,40,33),dark)
        d.polygon([(16,41),(22,34),(48,34),(42,42)],brass,ink)
        d.polygon([(19,40),(23,36),(45,36),(41,40)],'#241626')
        d.line((21,40,24,38,42,38),'#41232a')
        for x in (17,35):
            d.line((x,26,x+5,34),brass,2)
    else:
        # Perfil do tampo com vinco entre as ripas e reflexo na curva.
        d.polygon([(16,42),(15,34),(18,29),(23,27),(43,27),(47,30),(48,36),(42,43)],ink)
        d.polygon([(38,29),(43,28),(46,31),(47,35),(41,41)],tint(wood,-30),dark)
        for j,v in enumerate((35,49,10,-32,24,43,22,-7,-36,9,-12,-32,-48)):
            x=20-[0,1,2,3,3,4,4,4,4,4,4,3,3][j]
            d.line((x,28+j,x+22,28+j),tint(wood,v))
        for x in (17,35):
            for off,c in enumerate([ink,gold,brass,dark,ink]):
                a=x+off
                d.line([(a+4,28),(a+1,31),(a,34),(a+1,41)],c)
            d.line((x+1,34,x+2,34),gold)
            d.point((x+2,38),ink)
        d.line((16,40,41,40,47,35),ink)
        d.line((17,41,41,41,47,36),brass)
        d.rectangle((25,38,34,45),ink)
        d.rectangle((26,39,33,44),dark)
        d.line((26,44,26,39,33,39),gold)
        diamond(d,30,40,4,brass,ink)
        diamond(d,30,40,2,gem)
        d.point((30,39),'#fff9ef')
    d.rectangle((28,43,33,48),brass,ink)
    d.line((29,44,32,44),gold)
    d.line((30,45,30,47),ink)
    d.point((31,45),ink)
    return im

def prop(k,name):
    if name=='barrel': return barrel(k)
    if name in ('chest','chest_open'): return chest(k,name=='chest_open')
    im,d=canvas(64)
    stone,cap,wood,cloth,light,ink=P[k]
    rng=Random(937+k)
    def block(x,y,w,b,h,c,top=None):
        # x, y são o canto dos fundos na base. Altura recua nos dois eixos.
        d.polygon([(x-h,y+b-h),(x+w-h,y+b-h),(x+w,y+b),(x,y+b)],c,ink)
        d.polygon([(x+w-h,y-h),(x+w,y),(x+w,y+b),(x+w-h,y+b-h)],tint(c,-33),ink)
        d.rectangle((x-h,y-h,x+w-h,y+b-h),top or tint(c,36),ink)
        d.line((x-h+1,y-h+b-1,x-h+1,y-h+1,x-h+w-1,y-h+1),tint(top or c,40))
    def brazier(x,y):
        d.ellipse((x-7,y-12,x+7,y+1),(255,137,47,50))
        d.polygon([(x-4,y),(x-6,y-6),(x-3,y-5),(x,y-14),(x+2,y-6),(x+4,y-8),(x+5,y-2),(x+3,y)],'#dc4922',ink)
        d.polygon([(x-3,y-1),(x-1,y-9),(x+1,y-4),(x+3,y-5),(x+2,y-1)],'#ffb93d')
        d.line((x-1,y-1,x,y-5,x+1,y-1),'#ffffad',2)
        d.point((x+3,y-13),'#ff9e22')
    def flag(x,y):
        d.line((x,y,x,y-24),ink,3)
        d.line((x,y,x,y-23),'#e6b960')
        d.polygon([(x+1,y-21),(x+10,y-23),(x+19,y-20),(x+14,y-16),(x+19,y-11),(x+9,y-13),(x+1,y-10)],cloth,ink)
        d.line((x+2,y-20,x+10,y-22,x+16,y-20),light)
        diamond(d,x+8,y-17,3,light)
        diamond(d,x,y-24,2,'#ffe47a',ink)
    if name.startswith('market_') and name!='market_stall':
        d.ellipse((18,40,49,54),(18,10,28,85))
        block(21,38,24,12,6,wood)
        d.line((16,41,38,41),light)
        if name=='market_armas':
            for x,h in [(20,14),(27,20),(34,17)]:
                d.line((x,33,x,39),ink,3)
                d.polygon([(x-2,32),(x-2,35-h),(x,32-h),(x+2,35-h),(x+2,32)],'#899fbe',ink)
                d.line((x-1,31,x-1,35-h),'#e8ffff')
                d.rectangle((x-3,31,x+3,33),light,ink)
                diamond(d,x,37,2,light,ink)
        elif name=='market_armaduras':
            d.rectangle((26,18,29,37),wood,ink)
            d.polygon([(22,19),(34,19),(36,23),(34,31),(28,34),(21,31),(19,23)],'#566681',ink)
            d.polygon([(21,20),(32,20),(28,29),(22,27)],'#acbfd3')
            d.line((22,20,28,23,33,20),light,2)
            for x in (20,35):
                d.ellipse((x-4,17,x+3,24),'#819ab8',ink)
                d.line((x-3,21,x-2,19,x+1,19),'#e3ffff')
                d.line((x-3,23,x+2,23),light)
            diamond(d,28,25,3,cloth,ink)
            d.line((22,30,28,32,33,30),light)
        elif name=='market_pocoes':
            for x,y,c in [(19,30,'#68c841'),(26,28,'#9356ff'),(33,30,'#fed252'),
                          (22,38,'#f73860'),(31,38,'#29bafa')]:
                d.ellipse((x-4,y-8,x+4,y),tint(c,-60),ink)
                d.ellipse((x-3,y-7,x+2,y-3),c)
                d.rectangle((x-2,y-11,x+2,y-7),'#916047',ink)
                d.line((x-1,y-10,x+1,y-10),light)
                d.line((x-2,y-6,x-2,y-4),'#ffffff')
        elif name=='market_magia':
            for x,h,c in [(21,14,'#49caff'),(27,23,'#c97dff'),(34,12,'#67f3b2')]:
                shard(d,x,36,h,c)
            diamond(d,21,14,2,'#ffffff')
            diamond(d,35,20,1,light)
        elif name=='market_guilda':
            d.line((29,37,29,10),ink,3)
            d.line((29,36,29,9),light)
            d.polygon([(18,13),(38,13),(38,29),(28,35),(18,29)],cloth,ink)
            d.line((20,14,20,28,28,33,36,28,36,14),light)
            d.rectangle((16,11,40,14),wood,ink)
            for x in (16,40): diamond(d,x,12,2,light,ink)
            diamond(d,28,23,6,light,ink)
            diamond(d,28,23,3,cloth)
        else:
            for x,y,n in [(19,32,3),(26,31,6),(34,33,4),(23,39,2),(32,39,3)]:
                for j in range(n):
                    h=y-2*j
                    d.ellipse((x-4,h-4,x+4,h),'#ffbc38','#814129')
                    d.line((x-2,h-3,x+1,h-3),'#fff6a8')
        return im
    if name=='merlon':
        # As ameias saem do plano superior e avançam sobre o tile de trás.
        block(16,26,8,8,9,stone,cap)
        d.line((9,26,15,26),tint(stone,28))
        if k==1: diamond(d,11,21,2,cloth)
        if k in ICE: d.line((8,23,14,23),'#edffff')
        return im
    if name in ('gate','gate_e','gate_s'):
        # A torre ocupa [14,31] em cada eixo. A alvenaria recua 26 pixels
        # no topo. A base termina no limite da célula em vez de invadir a rua.
        block(30,40,17,17,26,stone,cap)
        for z in (0,6,12,18,24):
            x,y=47-z,57-z
            d.line((x-17,y,x,y,x,y-17),ink)
            d.line((x-17,y-1,x-2,y-1),tint(stone,23))
            d.line((x-1,y-16,x-1,y-2),tint(stone,-12))
            u=6 if z%12 else 11
            d.line((x-u,y,x-u-5,y-5),tint(stone,-42))
            d.line((x,y-u,x-5,y-u-5),tint(stone,-57))
        d.line((21,31,47,57),ink)
        d.line((20,31,46,57),tint(stone,39))
        for x,y in ((20,39),(30,33)):
            d.line((x-3,y-3,x+2,y+2),ink,3)
            d.line((x-2,y-2,x+2,y+2),cloth)
        # A muralha que sai para leste/sul passa À FRENTE da base.
        # Repõe somente os pontos em que o raio atinge a parede primeiro.
        if name!='gate':
            east=name=='gate_e'
            joint=tile(k,2 if east else 4,0,'wall',masonry(k,0),masonry(k,0,True))
            for y in range(32):
                for x in range(32):
                    a,b=(x,y) if east else (y,x)
                    if a>=12 and a>b and joint.getpixel((x,y))[3]:
                        im.putpixel((16+x,26+y),joint.getpixel((x,y)))
        block(7,17,21,21,5,stone,cap)
        d.rectangle((5,15,20,30),tint(stone,-31),ink)
        d.rectangle((7,17,18,28),stone)
        for x in (2,18):
            for y in (12,28):
                d.rectangle((x,y,x+5,y+5),cap,ink)
                d.line((x+1,y+4,x+1,y+1,x+4,y+1),tint(cap,39))
        d.rectangle((10,26,16,29),wood,ink)
        flag(13,27)
        return im
    if name in ('stairs','entry'):
        # Soleira central sempre dentro da célula transitável.
        d.ellipse((9,36,55,61),(15,9,24,98))
        d.polygon([(11,32),(42,32),(55,57),(22,57)],ink)
        for i in range(6):
            x,y=14+i*2,34+i*4
            shade=(i if name=='stairs' else 5-i)*18-69
            d.rectangle((x,y,x+25,y+2),tint(stone,shade))
            d.line((x,y,x+25,y),tint(cap,shade))
        for x in (15,45):
            d.line((x-4,32,x+10,57),ink,5)
            d.line((x-4,32,x+10,57),cap,2)
        if name=='stairs':
            for x in (13,43):
                d.line((x,27,x+10,52),ink,3)
                d.line((x,27,x+10,52),cap)
                d.line((x,27,x,33),light,2)
                d.line((x+10,52,x+10,56),ink,2)
                block(x,32,6,6,6,stone,cap)
                diamond(d,x-3,28,2,light)
            return im
        # Pórtico sobre a escada, com pilares e motivos próprios de cada destino.
        d.polygon([(10,35),(9,22),(15,12),(25,8),(38,9),(47,19),(49,34)],ink)
        for x in (16,46):
            block(x,28,8,8,14,stone,cap)
            block(x,32,9,6,4,stone,cap)
            d.line((x-9,21,x+2,31),light)
        for r,c in [(20,ink),(19,stone),(17,cap),(15,stone),(13,ink)]:
            d.pieslice((23-r,26-r,23+r,26+r),180,360,c)
        for x,y in ((9,15),(15,10),(31,10),(37,15)):
            d.line((x-1 if x<23 else x+1,y-2,x+2 if x<23 else x-2,y+2),ink)
        for x in (15,31):
            d.line((x,21,x,31),tint(stone,-36),2)
        if k in (6,7,8,10):
            d.rectangle((6,13,41,18),wood,ink)
            d.line((7,14,40,14),tint(wood,55))
            for x in (10,36):
                d.rectangle((x-2,11,x+2,20),cloth,ink)
                d.point((x,14),light)
                if k==7: foliage(d,x,12,17,rng,light)
            if k==8:
                for x in (26,36): d.line((x,39,x+10,56),ink,2)
            if k==10: flag(40,28)
        if k in (12,13):
            d.polygon([(2,16),(23,2),(45,16)],cap,ink)
            d.polygon([(10,14),(23,6),(36,14)],cloth,ink)
            d.line((4,17,42,17),light,2)
            if k==13:
                for x in (13,18,27,32): d.polygon([(x-2,18),(x+2,18),(x,26)],cap)
        if k in (14,15,16,17,6):
            for x,h in ((7,12),(12,16),(37,13),(42,9)): shard(d,x,21,h,light if k!=6 else cap)
        if k in (5,9):
            for x in (14,19,24,29,34):
                d.line((x,17,x,24+(x%3)*2),stone,2)
            d.ellipse((16,7,30,18),'#e1d2ae',ink)
            d.rectangle((20,16,26,20),'#b5997b')
            for x in (19,25): d.rectangle((x,12,x+2,14),ink)
        else:
            diamond(d,23,12,6,cloth,ink)
            diamond(d,23,12,3,light)
        if k==11:
            d.rectangle((15,4,31,15),ink)
            d.rectangle((17,5,29,12),'#ff9c39')
            d.rectangle((19,5,27,11),'#fff798')
            d.polygon([(11,5),(23,0),(35,5)],wood,ink)
        for x in (13,45):
            if k in (16,8,5): brazier(x,36)
            else: diamond(d,x,34,3,light,ink)
        return im
    wide=name in ('market_stall','forge','tribal_tent','fountain')
    w=23 if wide else 15
    d.ellipse((34-w,42,35+w,57),(12,8,19,92))
    if name=='crate':
        block(28,38,19,16,12,wood)
        for x in (20,25,30): d.line((x,28,x,40),wood)
        d.line((19,43,41,53),tint(wood,45),2)
        d.line((33,29,42,39,43,49),tint(wood,-23),2)
        d.line((36,29,45,39,46,50),tint(wood,-8))
        for x,y in ((18,28),(32,28),(19,40),(32,40),(31,52),(44,52)): d.point((x,y),cap)
        d.line((19,40,32,28),ink,2)
        d.line((18,39,31,27),tint(wood,65))
    if name in ('market_stall','forge'):
        block(18,43,36,12,6,wood)
        for x in (17,50):
            d.line((x,43,x-6,20),ink,5)
            d.line((x,43,x-6,20),tint(wood,35),2)
        for x in range(17,49,6):
            c=rng.choice(['#d74123','#e8b036','#83aa40']) if name!='forge' else '#748694'
            d.ellipse((x,37,x+6,43),c,ink)
            d.point((x+2,38),'#fff4a2')
        if name=='forge':
            d.polygon([(19,37),(27,40),(26,45),(37,45),(35,40),(42,37),(42,34),(19,34)],'#697186',ink)
            d.line((21,35,40,35),'#c5dadb')
        for i in range(7):
            x=4+i*7
            c=('#723331' if name=='forge' else cloth) if i%2==0 else '#f1d199'
            d.polygon([(x,11),(x+6,11),(x+12,23),(x+12,26),(x+9,29),(x+5,26),(x+5,23)],c,ink)
            d.line((x+1,12,x+5,12),tint(c,45))
            d.line((x+6,24,x+11,24),tint(c,-40))
        d.line((4,10,52,10),ink,2)
    if name in ('fountain','well'):
        for y in range(51,40,-2):
            r=19 if wide else 14
            d.ellipse((31-r,y-7,31+r,y+7),stone,ink if y in (51,45,41) else None)
        d.ellipse((33-r,35,29+r,46),'#257181' if wide else ink,cap,2)
        if wide:
            for x in (19,43):
                d.arc((x-6,29,x+6,54),180,359,'#b8ffec',2)
            d.rectangle((27,21,34,41),stone,ink)
            d.ellipse((19,20,43,30),stone,ink)
            d.ellipse((20,18,42,26),'#57cdd9',cap,2)
            d.line((31,10,31,22),'#dbffff',2)
            for x in (24,37): d.line((x,23,x,38),'#baffff',2)
        else:
            for x in (17,42): d.rectangle((x,20,x+3,41),wood,ink)
            d.line((17,28,42,28),wood,3)
            d.line((32,28,32,41),cap)
            d.polygon([(7,24),(19,10),(37,10),(51,24)],cloth,ink)
            d.polygon([(7,24),(19,10),(25,24)],tint(wood,-20),ink)
            for x in (21,26,31,36): d.line((x,11,x+11,23),tint(cloth,35))
            d.line((8,24,50,24),cap,2)
            if k==1:
                for x in (14,21,28,35,42): diamond(d,x,24,2,light,ink)
            elif k==0:
                foliage(d,14,20,10,rng,light)
            elif k in ICE:
                for x in range(11,50,3): d.line((x,23,x,23+rng.randrange(2,7)),cap,2)
    if name in ('statue','tribal_totem','signpost'):
        if name=='signpost':
            d.rectangle((30,19,34,51),wood,ink)
            for i in range(2):
                y=22+i*10
                d.polygon([(18,y),(40,y),(46,y+4),(40,y+8),(18,y+8)],tint(wood,36),ink)
                d.line((20,y+1,39,y+1),cap)
                d.line((23,y+4,36,y+4),ink)
            return im
        block(25,40,20,14,6,stone,cap)
        body=wood if name=='tribal_totem' else stone
        d.polygon([(20,43),(25,28),(19,21),(27,18),(40,22),(36,30),(41,43)],body,ink)
        d.line((23,41,29,28,22,22),tint(body,40),2)
        d.line((35,41,32,28,38,23),tint(body,-28),3)
        d.polygon([(22,18),(23,12),(29,8),(36,11),(38,18),(31,24)],body,ink)
        d.line((24,14,30,11,36,14),cap,2)
        for x in (26,33): d.point((x,17),light)
        diamond(d,30,27,4,cloth,ink)
        if name=='tribal_totem':
            for a in (-1,1):
                d.polygon([(30+a*5,17),(30+a*16,7),(30+a*13,18),(30+a*5,21)],cap,ink)
                d.line((30+a*5,20,30+a*12,19),cloth,2)
        else:
            d.line((40,18,40,43),ink,3)
            diamond(d,40,17,5,cap,ink)
    if name=='tribal_tent':
        d.polygon([(5,50),(24,14),(37,14),(58,48),(44,54),(20,54)],cloth,ink)
        d.polygon([(6,49),(24,15),(20,53)],tint(cloth,-31),ink)
        d.polygon([(24,53),(30,28),(43,53)],ink)
        for x in (18,47):
            d.line((x,54,60-x,8),ink,3)
            d.line((x,54,60-x,8),cap)
        for x in (17,43): diamond(d,x,37,4,light,ink)
        d.line((21,19,38,19),light,2)
    if name in ('campfire','torch'):
        if name=='torch':
            block(33,44,7,6,11,wood)
            d.rectangle((21,29,32,36),stone,ink)
            d.line((22,32,31,32),cap,2)
            brazier(26,31)
        else:
            for x,y in [(17,43),(24,38),(33,37),(40,39),(44,45),(41,50),(31,52),(22,50)]:
                d.ellipse((x-4,y-3,x+4,y+3),stone,ink)
                d.line((x-2,y-1,x+1,y-1),cap)
            for x in (26,34,30): brazier(x,44 if x!=30 else 37)
    return im

PROPS=['gate','entry','stairs','well','fountain','market_stall','forge','statue','crate',
       'barrel','chest','signpost','tribal_tent','tribal_totem','campfire','torch','gate_e','gate_s','chest_open','merlon',
       'market_armas', 'market_armaduras', 'market_pocoes', 'market_magia', 'market_guilda', 'market_banco']

def floor_panel(k,n):
    """Pisos de oito variações. A última reserva a incrustação do recinto."""
    rng=Random(369*k+n)
    stone,cap,wood,cloth,light,ink=P[k]
    color=['#675f69','#846d58','#766746','#896448','#796772','#98715a','#906a52',
           '#c99158','#b98050','#7d96b1','#88abc1','#6a5157','#564759'][k-5]
    im,d=canvas()
    d.rectangle((0,0,31,31),color)
    if k in ROCK or k==8:
        for i in range(95):
            x,y=rng.randrange(32),rng.randrange(32)
            d.line((x,y,x+rng.randrange(3),y),tint(color,rng.choice((-12,8,5,15,-6))))
        for i in range(5):
            x,y=rng.randrange(29),rng.randrange(29)
            d.line((x,y,x+2,y),tint(color,25))
            d.line((x,y+1,x+1,y+1),tint(color,-28))
        if n==1:
            for i in range(7):
                x,y=rng.randint(6,22),rng.randint(5,24)
                d.ellipse((x,y,x+4,y+3),tint(color,-17),tint(color,-28))
                d.line((x+1,y,x+3,y),tint(color,26))
        if k==7 and n in (2,4):
            for _ in range(45):
                x,y=rng.randint(6,26),rng.randint(6,26)
                d.line((x,y,x-1,y-2),rng.choice(('#454b2e','#6e8137','#8a9442')))
        if k==8 and n in (2,4):
            d.line((5,9,19,14,25,25,14,29,3,24,5,9),tint(color,-16))
            d.line((6,10,19,15),tint(color,21))
    elif k==11:
        return dock(3,0).transpose(Image.Transpose.ROTATE_90)
    else:
        w,h=(16,16) if k in (5,12) else (32,16)
        for y in range(0,32,h):
            for x in range(0,32,w):
                col=tint(color,rng.randint(-5,5))
                d.rectangle((x,y,x+w-1,y+h-1),tint(color,-32))
                d.rectangle((x+1,y+1,x+w-1,y+h-1),col)
                d.line((x+1,y+h-2,x+1,y+1,x+w-2,y+1),tint(color,17))
                for _ in range(22):
                    u=x+rng.randint(2,w-3)
                    v=y+rng.randint(2,h-3)
                    d.line((u,v,u+1,v),tint(color,rng.randrange(-12,13)))
        if n in (2,4):
            d.line((18,1,13,5,14,10,6,15),tint(color,-28))
            d.line((14,6,17,8,19,8),tint(color,-28))
        if k==14 and n in (0,1,6):
            for _ in range(35):
                x,y=rng.randint(4,25),rng.randint(4,25)
                d.line((x,y,x+4,y-3),tint(color,27))
    if n==7:
        # Selo embutido, com motivos diferentes nos templos e nas grutas.
        if k in (6,8,13):
            for x,y in [(10,14),(17,9),(19,20)]:
                d.polygon([(x-4,y),(x,y-3),(x+4,y-1),(x+2,y+2),(x-3,y+2)],tint(color,9),tint(color,-28))
                d.line((x-3,y,x,y-2,x+2,y-1),tint(color,35))
        else:
            for r,col in ((13,-34),(12,17),(9,-38)):
                diamond(d,16,16,r,None,tint(color,col))
            if k in ICE:
                for x,y in ((0,7),(5,5),(5,-5),(7,0)): d.line((16-x,16-y,16+x,16+y),cap)
            elif k==7:
                for i in range(4):
                    d.line((16,10,16,22),ink)
                    d.line((11,12+i*2,16,16+i*2,21,12+i*2),'#98ae4a')
            elif k in (16,17):
                d.line((17,9,12,16,18,16,15,23),light,2)
            elif k==12:
                d.polygon([(9,16),(16,12),(23,16),(16,20)],cloth,ink)
                diamond(d,16,16,2,light)
            else:
                diamond(d,16,16,6,cloth,ink)
                diamond(d,16,16,3,cap)
    return im

def main():
    walls=Image.new('RGBA',(32*32,32*(15+len(P)-5)))
    props=Image.new('RGBA',(64*len(PROPS),64*len(P)))
    for k in range(len(P)):
        if k<5:
            for side in (1,2):
                walls.paste(dock_edge(k,side),((16+side)*32,(k*3+2)*32))
        if k>=5:
            for n in range(8):
                walls.paste(rock_cell(k,n,masonry(k,0),masonry(k,0,True),False),((24+n)*32,(k+10)*32))
                walls.paste(floor_panel(k,n),((8+n)*32,(k+10)*32))
        for i,name in enumerate(PROPS):
            im=prop(k,name)
            assert im.getbbox(),name
            props.paste(im,(i*64,k*64))
        for j,kind in enumerate(('wall','fence','dock','mass')):
            if (k>=5) != (kind=='mass'): continue
            for alt in range(1 if kind in ('dock','fence') else 2):
                top=masonry(k,alt,True)
                face=surface(k,alt,kind=='fence')
                for mask in range(8 if kind=='mass' else 16):
                    im=dock(k,mask) if kind=='dock' else tile(k,mask,alt,kind,face,top)
                    walls.paste(im,((mask+alt*16)*32,(k*3+j if k<5 else k+10)*32))
    walls.save(OUT/'architecture.png')
    props.save(OUT/'structure_props.png')

if __name__=='__main__':
    main()
