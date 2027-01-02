"""Arte das cortes, ofícios e insígnias. Rodar com py -B tools/build_courts.py."""
from pathlib import Path
import json
from PIL import Image, ImageDraw
from build_houses import tint
from build_regional_npcs import regional

ASSETS = Path(__file__).resolve().parents[1] / 'assets'
CHARS = ASSETS / 'chars'
ITEMS = ASSETS / 'sprites/items'
PALETTES = {
    'bastiao': ('#346444', '#a8d264', '#844c2c', '#c9ae78'),
    'altarrubra': ('#933843', '#ffad55', '#79472c', '#cd9570'),
    'porto_bruma': ('#236482', '#63ddcc', '#594459', '#a2b7ba'),
    'solmorto': ('#217571', '#ffcb52', '#a35324', '#f6c77b'),
    'fortefrio': ('#454785', '#8beaff', '#504871', '#acc7df'),
}
BASE = dict(crown='merchant', leather='blacksmith', grower='villager', runner='merchant',
            baker='healer', watch='guard', patrol='guard')
INK, GOLD, LIGHT = '#291e31', '#dda044', '#fff0ab'


def gem(d, x, y, r, col, edge=INK):
    d.polygon([(x-r,y),(x,y-r),(x+r,y),(x,y+r)],col,edge)
    d.point((x,y-1),LIGHT)


def costume(role, place, colors):
    base = 'healer' if role=='crown' and place in ['altarrubra','fortefrio','porto_bruma'] else BASE[role]
    src = CHARS / ('pl_npc_'+base)
    im = Image.open(src.with_suffix('.png')).convert('RGBA')
    size = im.height//4
    cloth, jewel, hide, stone = colors
    for row in range(4):
        for frame in range(9):
            # Acessórios acompanham a cabeça e os passos da animação.
            tile = im.crop((frame*size,row*size,(frame+1)*size,(row+1)*size))
            y = tile.getbbox()[1]
            a,_,b,_ = tile.crop((0,y,size,y+5)).getbbox()
            x = size//2 if base=='guard' else (a+b)//2
            for j in range(y+6, size-6):
                for i in range(size):
                    r,g,b,alpha = tile.getpixel((i,j))
                    if alpha and max(r,g,b)>49:
                        if role in ['watch','patrol'] and r<g*1.3:
                            continue
                        if j>y+18 and role not in ('crown','baker','grower'):
                            continue
                        if r>g*1.22 and g>80 and role!='runner':
                            continue
                        color = hide if role=='leather' else cloth
                        tile.putpixel((i,j), (*tint(color,(r+g+b)//3-110),alpha))
            d=ImageDraw.Draw(tile)
            if role=='crown':
                d.polygon([(x-6,y-3),(x-2,y),(x,y-5),(x+2,y),(x+6,y-3),(x+5,y+4),(x-5,y+4)],GOLD,INK)
                d.line((x-4,y+2,x+4,y+2),LIGHT)
                gem(d,x,y+1,2,jewel)
                if row in (0,2):
                    d.line((x-6,y+9,x,y+13,x+6,y+9),GOLD,2)
                    gem(d,x,y+13,2,jewel)
                if row==2:
                    d.line((x+9,y+6,x+9,y+28),INK,3)
                    d.line((x+9,y+7,x+9,y+27),GOLD)
                    gem(d,x+9,y+5,3,jewel)
            elif role=='baker':
                for dx in [-3,3,0]:
                    dy=y-2 if dx==0 else y
                    d.ellipse((x+dx-4,dy-2,x+dx+3,dy+5),'#fff2d8',INK)
                d.rectangle((x-5,y+2,x+5,y+5),'#e3cfa8',INK)
                if row==2:
                    d.rectangle((x-4,y+12,x+3,y+22),'#f7dfbc','#765547')
                    d.line((x-3,y+17,x+2,y+17),hide,2)
            elif role in ('runner','leather'):
                if role=='leather':
                    if row==2:
                        d.rectangle((x-4,y+10,x+4,y+21),hide,INK)
                        d.rectangle((x-3,y+16,x+3,y+19),tint(hide,-16),INK)
                        d.line((x-2,y+11,x-2,y+14),LIGHT)
                if row in [0,2]:
                    d.line((x-5,y+9,x+5,y+19),'#422733',3)
                    d.line((x-5,y+9,x+5,y+19),'#cd8641')
                    d.rectangle((x+1,y+17,x+8,y+23),'#97522e',INK)
                    d.line((x+2,y+18,x+7,y+18),GOLD)
                    d.point((x+5,y+20),LIGHT)
            if role!='crown':
                regional(d,role,place,colors,row,x,y)
            im.paste(tile,(frame*size,row*size))
    dst = CHARS / f'pl_npc_{role}_{place}'
    im.save(dst.with_suffix('.png'))
    meta=json.loads(src.with_suffix('.json').read_text())
    meta['layers'][0]['texture']='res://assets/chars/'+dst.name+'.png'
    dst.with_suffix('.json').write_text(json.dumps(meta,indent='\t')+'\n')


def bag(im, x, y, cloth, jewel):
    d=ImageDraw.Draw(im)
    d.arc((x-6,y-12,x+6,y),160,375,INK,4)
    d.arc((x-5,y-11,x+5,y-1),160,375,GOLD,2)
    d.rounded_rectangle((x-11,y-6,x+11,y+10),4,'#743e2f',INK,2)
    d.rounded_rectangle((x-9,y-7,x+9,y+8),3,'#bb6634',INK)
    d.polygon([(x-9,y-6),(x+9,y-6),(x+8,y),(x,y+4),(x-8,y)],cloth,INK)
    d.line((x-8,y-5,x+8,y-5),LIGHT)
    for dx in [-6,6]:
        d.rectangle((x+dx-1,y-6,x+dx+1,y+8),'#66342a',INK)
        d.line((x+dx-1,y+2,x+dx+1,y+2),GOLD)
    gem(d,x,y+2,3,jewel)


def insignia(d,x,y,n,col):
    if n==0:
        d.polygon([(x-6,y+4),(x-5,y-4),(x+5,y-7),(x+6,y),(x,y+5)],col,INK)
        d.line((x-6,y+6,x+3,y-4),LIGHT)
    elif n==1:
        d.ellipse((x-6,y-6,x+6,y+6),col,INK)
        d.polygon([(x-3,y-1),(x,y-5),(x+3,y-1),(x+4,y+2),(x-4,y+2)],LIGHT,INK)
    elif n==2:
        gem(d,x,y,7,col)
        d.line((x-4,y,x+4,y),LIGHT)
        d.line((x,y-4,x,y+4),LIGHT)
    elif n==3:
        for dx,dy in ((0,7),(5,5),(7,0),(5,-5)):
            d.line((x-dx,y-dy,x+dx,y+dy),GOLD,3)
        d.ellipse((x-5,y-5,x+5,y+5),col,INK)
        gem(d,x,y,2,LIGHT)
    else:
        for dx,dy in ((0,7),(5,4),(5,-4)):
            d.line((x-dx,y-dy,x+dx,y+dy),INK,4)
            d.line((x-dx,y-dy,x+dx,y+dy),col,2)
        gem(d,x,y,3,LIGHT)

def court(n,place,colors):
    cloth,jewel,hide,stone=colors
    im=Image.new('RGBA',(384,256))
    d=ImageDraw.Draw(im)
    # Piso em mosaico, plataforma do trono, passadeira e bandeiras da corte.
    for y in range(0,192,16):
        for x in range(0,352,16):
            col=tint(stone, -10 if (x+y)%32 else -24)
            d.rectangle((x,y,x+15,y+15),col,tint(stone,-48))
            d.line((x+1,y+14,x+1,y+1,x+14,y+1),tint(stone,6))
            gem(d,x,y,2,hide)
    for x in [48,304]:
        for y in [48,144]:
            for r,c in [(45,hide),(42,GOLD),(39,cloth),(33,stone),(29,hide),(25,cloth)]:
                gem(d,x,y,r,c)
            for i in [-14,14]:
                gem(d,x+i,y,5,jewel)
                gem(d,x,y+i,5,jewel)
            insignia(d,x,y,n,jewel)
    for i in range(3):
        d.rectangle((96+i*4,0,254-i*4,84-i*5),tint(stone,-20+i*17),INK)
        d.line((98+i*4,82-i*5,252-i*4,82-i*5),LIGHT)
    d.rectangle((136,1,215,191),cloth,INK)
    for x in (139,146,205,212):
        d.line((x,2,x,191),GOLD,2)
        for y in range(8,192,12):
            gem(d,x,y,3,jewel)
    for y in range(17,192,32):
        gem(d,176,y,16,tint(cloth,19),tint(cloth,-30))
        insignia(d,176,y,n,jewel)
    from voxel_art import Volume, ramp
    palette = {k: ramp(c) for k,c in dict(cloth=cloth, wood=hide, stone=stone, gold=GOLD, gem=jewel).items()}
    throne = Volume(40, 40, palette, (37, 22, 15))
    throne.box(4, 8, 0, 35, 30, 7, "wood", 0, "x")
    throne.box(6, 9, 8, 33, 29, 10, "cloth", 1)
    throne.box(4, 6, 8, 35, 10, 30, "wood", 0, "z")
    throne.box(6, 10, 11, 33, 11, 28, "gold", 1)
    throne.box(8, 11, 12, 31, 12, 26, "cloth")
    for a in (4, 32):
        throne.box(a, 10, 7, a+3, 30, 15, "wood")
        throne.box(a, 10, 16, a+3, 30, 16, "gold")
        throne.ball(a+1, 29, 18, 2, 2, 2, "gem", 1)
        throne.ball(a+1, 8, 32, 2, 2, 2, "gold", 2)
    for z in range(15, 26):
        width = 5 - abs(z-20)
        throne.box(20-width, 13, z, 20+width, 13, z, "gem", 1)
    sprite, dx, dy = throne.render()
    # Separate throne on the blocked tile north of the ruler.
    assert 0 <= 32+dx <= 96-sprite.width and 0 <= 28+dy <= 64-sprite.height, (dx,dy,sprite.size)
    im.alpha_composite(sprite, (192+32+dx, 192+28+dy))
    # Estandarte pendurado na face da parede.
    banner = Image.new("RGBA",(24,22))
    face = ImageDraw.Draw(banner)
    face.polygon([(2,0),(21,0),(21,16),(12,21),(2,16)],cloth,INK)
    face.line((4,1,4,15,12,19,19,15,19,1),GOLD)
    insignia(face,12,9,n,jewel)
    face.rectangle((0,0,23,2),GOLD,INK)
    im.alpha_composite(banner,(84,192+26+9))
    d.rectangle((139,228,180,241),hide,INK)
    d.rectangle((139,226,180,231),GOLD,INK)
    bag(im,160,216,hide,jewel)
    return im


def halls(atlas):
    """Piso do salão de 21 x 14 células, montado com as peças do salão de
    11 x 6: o trono e a passadeira no centro, tapetes dos dois lados."""
    out = Image.new('RGBA',(672,448*(atlas.height//256)))
    for n in range(atlas.height//256):
        src = atlas.crop((0,n*256,352,n*256+192))
        hall = Image.new('RGBA',(672,448))
        # Lajes: a faixa livre entre a passadeira e os tapetes.
        slab = src.crop((224,96,256,192))
        for y in range(0,448,96):
            for x in range(0,672,32):
                hall.paste(slab,(x,y))
        hall.paste(src.crop((96,0,256,192)),(256,0))
        lane = src.crop((136,96,216,192))
        for y in range(192,448,96):
            hall.paste(lane,(296,y))
        rug = src.crop((0,0,96,96))
        mask = Image.new('L',(96,96))
        ImageDraw.Draw(mask).polygon([(48,1),(94,47),(48,94),(1,47)],fill=255)
        for x in (64,512):
            for y in (32,176,320):
                hall.paste(rug,(x,y),mask)
        out.paste(hall,(0,n*448))
    out.save(ASSETS/'tiles/courts_hall.png')


def build(world_only=False):
    atlas=Image.new('RGBA',(384,256*len(PALETTES)))
    for i,(place,colors) in enumerate(PALETTES.items()):
        atlas.paste(court(i,place,colors),(0,256*i))
        if world_only:
            continue
        for role in BASE:
            costume(role,place,colors)
        cloth,jewel,hide,stone=colors
        for kind in ('regalia','relic'):
            im=Image.new('RGBA',(32,32))
            d=ImageDraw.Draw(im)
            if kind=='regalia':
                for r,c in [(6,INK),(4,'#ad5927'),(2,'#ffdb75')]:
                    d.ellipse((6,7,26,28),outline=c,width=r)
                d.arc((7,9,25,27),20,112,LIGHT,2)
            else:
                gem(d,16,16,14,hide)
                gem(d,16,16,12,GOLD)
                gem(d,16,16,10,cloth)
            insignia(d,16,9 if kind=='regalia' else 16,i,jewel)
            im.save(ITEMS/f'{kind}_{place}.png')
    atlas.save(ASSETS/'tiles/courts.png')
    halls(atlas)
    if world_only:
        return
    im=Image.new('RGBA',(32,32))
    bag(im,16,16,'#593477','#59ebd3')
    im.save(ITEMS/'folded_satchel.png')


if __name__=='__main__':
    import sys
    build("--world-only" in sys.argv)

