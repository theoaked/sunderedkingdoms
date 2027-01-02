"""Arquitetura em pixel art. Rodar py tools/build_architecture.py e reimportar no Godot.
A vista segue build_houses: um ponto (x,y,z) aparece em (x,y-z), e cada célula de
muralha, cerca ou rocha é desenhada inteira dentro dela mesma.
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

# Topo de 12 px e face de 20: a parede cabe na própria célula.
TOP = 12
# Bits da máscara: norte, leste, sul, oeste (SIDES em architecture.gd).
N,E,S,W = 1,2,4,8

def rock_cell(k,mask,face,top):
    """Massa de rocha ou parede de masmorra. A face só aparece sem rocha ao sul."""
    im,d=canvas()
    stone,cap,wood,cloth,light,ink=P[k]
    end=32 if mask&S else TOP
    for y in range(32):
        for x in range(32):
            if y<end:
                c=top.getpixel((x,y))
                edge=min([20]+[n for n,bit in ((y,N),(31-x,E),(end-1-y,S),(x,W)) if not mask&bit])
                if edge<5:
                    c=rim(k,edge,x+y)
            else:
                c=face.getpixel((x,y-TOP))
                if x==0 and not mask&W or x==31 and not mask&E or y==31: c=ink
            d.point((x,y),c)
    return im

def rim(k,edge,at):
    """Beirada do topo, de fora para dentro."""
    stone,cap,_,cloth,_,ink=P[k]
    if edge in (2,3) and k in (1,12): return cloth
    if k in ROCK and edge==3 and at%7<3: return stone
    return [ink,tint(cap,28),cap,tint(cap,-24),tint(stone,-40)][edge]

def rock_corner(k,i):
    """Remate da quina côncava i (NE, SE, SO, NO), por cima da célula."""
    im,d=canvas()
    right,south=i<2,i in (1,2)
    for y in range(32):
        for x in range(32):
            dx=31-x if right else x
            # Ao sul da quina está a face da célula vizinha, mais baixa que o topo.
            dy=(0 if y>=TOP else TOP-1-y) if south else y
            if max(dx,dy)<5: d.point((x,y),rim(k,max(dx,dy),x+y))
    return im

def wall(k,mask,alt):
    """Muralha: faixa de 12 px de topo, com a face sul onde ela fica à mostra."""
    im,d=canvas()
    stone,cap,wood,cloth,light,ink=P[k]
    face,top=masonry(k,alt),masonry(k,alt,True)
    a,b=10,21
    x0,x1=(0 if mask&W else a),(31 if mask&E else b)
    def walk(x,y):
        """O topo passa por aqui? `y` pode cair fora da célula."""
        return 0<=y<TOP and (x0<=x<=x1) or a<=x<=b and (y<0 and mask&N or y>=TOP and mask&S)
    for y in range(32):
        for x in range(x0,x1+1):
            if walk(x,y):
                c=top.getpixel((x,y))
                sides=[(1,0),(-1,0),(0,1),(0,-1)]
                open_=lambda n: any(not walk(x+i*n,y+j*n) and 0<=x+i*n<32 or
                    (x+i*n<0 and not mask&W or x+i*n>31 and not mask&E) for i,j in sides)
                if open_(1): c=ink
                elif open_(2): c=tint(cap,25)
            else:
                c=face.getpixel((x,y-TOP))
                if x in (x0,x1) and not (x==0 or x==31): c=ink
                if y==31: c=ink
            d.point((x,y),c)
    return im

def fence(k,mask):
    """Duas travessas entre mourões. De norte a sul, só o topo da travessa."""
    im,d=canvas()
    _,cap,wood,cloth,light,ink=P[k]
    def along(y0,y1):
        for i,c in enumerate((ink,tint(wood,48),wood,ink)): d.line((14+i,y0,14+i,y1),c)
    if mask&N: along(0,13)
    x0,x1=(0 if mask&W else 16),(31 if mask&E else 16)
    if x1>x0:
        for y in (14,21):
            for j,c in enumerate((ink,tint(wood,48),wood,ink)): d.line((x0,y+j,x1,y+j),c)
    d.polygon([(13,28),(13,12),(16,8),(19,12),(19,28)],wood,ink)
    d.line((14,12,14,26),tint(wood,39))
    d.line((14,13,18,13),cap)
    d.point((16,20),light)
    if mask&S: along(16,31)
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
    """Face sul do cais, com as estacas; a leste só a beirada do topo."""
    im,d=canvas()
    _,cap,wood,_,_,ink=P[k]
    for i in range(8):
        d.line((0,i,31,i),[ink,wood,tint(wood,-12),tint(wood,-28),ink,
                            (11,10,28,123),(11,10,28,88),(11,10,28,48)][i])
    if side==1:
        im,d=canvas()
        for i,c in enumerate((ink,(11,10,28,110),(11,10,28,60))):
            d.line((i,0,i,31),c)
        return im
    for x in (5,21):
        d.rectangle((x,0,x+6,10),wood,ink)
        d.line((x+2,1,x+2,9),tint(wood,47))
        d.line((x+1,5,x+5,5),cap)
        d.line((x-1,11,x+7,11),(163,225,224,142))
    return im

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

def tribal(k, name):
    from build_quest_props import volume
    from voxel_art import ramp
    v = volume()
    stone, cap, wood, cloth, light, ink = P[k]
    v.ramps.update(wood=ramp(wood), hide=ramp(cloth), trim=ramp(cap))
    if name == "tribal_tent":
        # Square footing, stitched hide panels and a slit facing south.
        for z in range(24):
            r = 15 - z//2
            v.box(20-r,18-r,z,20+r,18+r,z,"hide",0)
            v.box(20-r,18+r,z,20+r,18+r,z,"hide",1 if z%6 else -1)
            for dx in (-r, r):
                v.box(20+dx,18+r,z,20+dx,18+r,z,"rope")
            if z<16:
                w = 5-z//3
                v.box(20-w,18+r,z,20+w,18+r,z,"black",-2)
                for dx in (-w-1,w+1):
                    v.box(20+dx,18+r,z,20+dx,18+r,z,"trim",1)
        v.box(16,14,24,24,22,24,"wood")
        v.cyl(20,18,25,27,1.5,"rope")
    else:
        v.cyl(20,18,0,3,8,"stone",1)
        v.box(16,15,4,24,21,22,"wood",0,"z",3)
        for z in (6,14,21):
            v.box(15,14,z,25,22,z+1,"hide")
        v.box(10,17,16,30,19,18,"wood")
        v.ball(20,18,24,5,4,4,"bone")
        v.front(17,25,["##.##","##.##","..#..","#.#.#"],{"#":("black",-1)})
        for x in (11,29):
            v.ball(x,18,13,2,2,3,"trim")
    im,x,y = v.render()
    pos = (14+x, 22+y)
    assert 0<=pos[0]<=64-im.width and 0<=pos[1]<=64-im.height, (name,pos,im.size)
    out = Image.new("RGBA",(64,64))
    out.paste(im,pos)
    return out


def prop(k,name):
    if name in ("tribal_tent","tribal_totem"): return tribal(k,name)
    if name=="fountain":
        from build_relief import fountain
        return fountain()
    if name=="statue":
        from world_stone import statue
        return statue(k%8,k)
    if name=='barrel': return barrel(k)
    if name in ('chest','chest_open'): return chest(k,name=='chest_open')
    im,d=canvas(64)
    stone,cap,wood,cloth,light,ink=P[k]
    rng=Random(937+k)
    def block(x,y,w,b,h,c,top=None):
        # x, y são o canto dos fundos na base; w, b e h, largura, fundo e altura.
        d.rectangle((x,y+b-h,x+w,y+b),c,ink)
        d.line((x+w-1,y+b-h+1,x+w-1,y+b-1),tint(c,-33))
        d.rectangle((x,y-h,x+w,y+b-h),top or tint(c,36),ink)
        d.line((x+1,y-h+b-1,x+1,y-h+1,x+w-1,y-h+1),tint(top or c,40))
    def brazier(x,y):
        d.ellipse((x-7,y-12,x+7,y+1),(255,137,47,50))
        d.polygon([(x-4,y),(x-6,y-6),(x-3,y-5),(x,y-14),(x+2,y-6),(x+4,y-8),(x+5,y-2),(x+3,y)],'#dc4922',ink)
        d.polygon([(x-3,y-1),(x-1,y-9),(x+1,y-4),(x+3,y-5),(x+2,y-1)],'#ffb93d')
        d.line((x-1,y-1,x,y-5,x+1,y-1),'#ffffad',2)
        d.point((x+3,y-13),'#ff9e22')
    def flag(x,y):
        a,b=x,y-20
        d.line((x,y,a,b),ink,3)
        d.line((x,y,a,b),cap)
        d.polygon([(a+1,b+1),(a+15,b+1),(a+22,b+8),(a+15,b+6),(a+10,b+9)],cloth,ink)
        d.line((a+3,b+2,a+14,b+2),light)
        diamond(d,a+10,b+4,2,light)
        diamond(d,a,b,2,light,ink)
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
        # Apoiada no topo da muralha, no meio da célula.
        block(28,35,8,6,6,stone,cap)
        d.line((29,36,35,36),tint(stone,28))
        if k==1: diamond(d,32,38,2,cloth)
        if k in ICE: d.line((29,30,35,30),'#edffff')
        return im
    if name in ('gate','gate_e','gate_s'):
        # Torre de 24 px no meio da célula, mais alta que a muralha.
        block(20,45,23,12,30,stone,cap)
        for z in range(4,26,7):
            y=57-z
            d.line((20,y,43,y),ink)
            d.line((21,y+1,42,y+1),tint(stone,23))
            for x in range(25 if z%2 else 30,43,10):
                d.line((x,y-5,x,y-1),tint(stone,-42))
        d.rectangle((30,36,33,46),ink)
        d.line((31,37,31,45),cloth)
        if name=='gate_s':
            # A muralha que segue para o sul passa na frente da base.
            joint=wall(k,S,0).crop((10,TOP,22,32))
            im.paste(joint,(26,26+TOP),joint)
        block(18,32,27,14,5,stone,cap)
        d.rectangle((21,30,42,38),tint(stone,-31),ink)
        d.rectangle((23,32,40,37),stone)
        for x in (18,40):
            for y in (25,36):
                d.rectangle((x,y,x+5,y+5),cap,ink)
                d.line((x+1,y+4,x+1,y+1,x+4,y+1),tint(cap,39))
        flag(31,34)
        return im
    if name in ('stairs','entry'):
        # Degraus dentro da célula transitável: quem sobe clareia, quem desce escurece.
        d.rectangle((15,34,49,57),ink)
        for i in range(6):
            y=35+i*4-i//3
            shade=(44-i*19) if name=='stairs' else i*18-69
            d.rectangle((17,y,47,y+2),tint(stone,shade))
            d.line((17,y,47,y),tint(cap,shade))
        if name=='stairs':
            for x in (15,49):
                d.line((x,30,x,52),ink,5)
                d.line((x,30,x,52),cap,2)
                for y in (36,56):
                    block(x-3,y-4,6,5,8,stone,cap)
                    diamond(d,x,y-10,2,light)
            return im
        # Pórtico ao fundo da escada, com motivos próprios de cada destino.
        for r,c in [(21,ink),(20,stone),(18,cap),(16,stone),(14,ink)]:
            d.pieslice((32-r,24-r,32+r,24+r),180,360,c)
        d.rectangle((18,24,46,36),ink)
        for x,y in ((18,13),(24,8),(40,8),(46,13)):
            d.line((x,y,x+(2 if x<32 else -2),y+3),ink)
        for x in (11,45):
            block(x,34,8,6,14,stone,cap)
            block(x-1,36,10,6,4,stone,cap)
            d.line((x+2,29,x+2,36),light)
        if k in (6,7,8,10):
            d.rectangle((13,11,51,16),wood,ink)
            d.line((14,12,50,12),tint(wood,55))
            for x in (18,46):
                d.rectangle((x-2,9,x+2,18),cloth,ink)
                d.point((x,12),light)
                if k==7: foliage(d,x,10,17,rng,light)
            if k==8:
                for x in (27,37): d.line((x,38,x,56),ink,2)
            if k==10: flag(49,28)
        if k in (12,13):
            d.polygon([(10,14),(32,0),(54,14)],cap,ink)
            d.polygon([(19,12),(32,4),(45,12)],cloth,ink)
            d.line((12,15,52,15),light,2)
            if k==13:
                for x in (22,28,36,42): d.polygon([(x-2,17),(x+2,17),(x,25)],cap)
        if k in (14,15,16,17,6):
            for x,h in ((16,12),(21,16),(44,13),(49,9)): shard(d,x,20,h,light if k!=6 else cap)
        if k in (5,9):
            for x in (22,27,32,37,42):
                d.line((x,15,x,22+(x%3)*2),stone,2)
            d.ellipse((25,5,39,16),'#e1d2ae',ink)
            d.rectangle((29,14,35,18),'#b5997b')
            for x in (28,34): d.rectangle((x,10,x+2,12),ink)
        else:
            diamond(d,32,10,6,cloth,ink)
            diamond(d,32,10,3,light)
        if k==11:
            d.rectangle((24,2,40,13),ink)
            d.rectangle((26,3,38,10),'#ff9c39')
            d.rectangle((28,3,36,9),'#fff798')
            d.polygon([(20,3),(32,-2),(44,3)],wood,ink)
        for x in (15,49):
            if k in (16,8,5): brazier(x,24)
            else: diamond(d,x,22,3,light,ink)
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
    if name=='well':
        for y in range(51,40,-2):
            d.ellipse((17,y-7,45,y+7),stone,ink if y in (51,45,41) else None)
        d.ellipse((19,35,43,46),ink,cap,2)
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
    if name=='signpost':
        d.rectangle((30,19,34,51),wood,ink)
        for i in range(2):
            y=22+i*10
            d.polygon([(18,y),(40,y),(46,y+4),(40,y+8),(18,y+8)],tint(wood,36),ink)
            d.line((20,y+1,39,y+1),cap)
            d.line((23,y+4,36,y+4),ink)
    if name in ('campfire','torch'):
        if name=='torch':
            block(29,46,6,5,14,wood)
            d.rectangle((26,30,38,37),stone,ink)
            d.line((27,33,37,33),cap,2)
            brazier(32,32)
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
    walls=Image.new('RGBA',(32*32,32*(15+2*(len(P)-5))))
    props=Image.new('RGBA',(64*len(PROPS),64*len(P)))
    for k in range(len(P)):
        if k<5:
            for side in (1,2):
                walls.paste(dock_edge(k,side),((16+side)*32,(k*3+2)*32))
        if k>=5:
            for n in range(8):
                walls.paste(floor_panel(k,n),(n*32,(k+23)*32))
            for n in range(4):
                walls.paste(rock_corner(k,n),((8+n)*32,(k+23)*32))
        for i,name in enumerate(PROPS):
            im=prop(k,name)
            assert im.getbbox(),name
            props.paste(im,(i*64,k*64))
        for j,kind in enumerate(('wall','fence','dock','mass')):
            if (k>=5) != (kind=='mass'): continue
            for alt in range(1 if kind in ('dock','fence') else 2):
                for mask in range(16):
                    im=(dock(k,mask) if kind=='dock' else fence(k,mask) if kind=='fence' else
                        wall(k,mask,alt) if kind=='wall' else rock_cell(k,mask,masonry(k,alt),masonry(k,alt,True)))
                    walls.paste(im,((mask+alt*16)*32,(k*3+j if k<5 else k+10)*32))
    walls.save(OUT/'architecture.png')
    props.save(OUT/'structure_props.png')

if __name__=='__main__':
    main()
