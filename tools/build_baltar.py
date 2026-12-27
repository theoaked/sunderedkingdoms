"""Roupa de deserto do Coureiro Baltar (Duna Partida): turbante, lenço e calça de linho
sobre a arte do coureiro do Bastião. Rodar com py -B tools/build_baltar.py."""
from pathlib import Path
import json
from PIL import Image, ImageDraw
from build_houses import tint

CHARS = Path(__file__).resolve().parents[1] / 'assets/chars'
INK, LINEN, SHADE, SASH = '#291e31', '#f1dfb8', '#c9a876', '#2f8580'


def build():
    im = Image.open(CHARS/'pl_npc_leather_bastiao.png').convert('RGBA')
    size = im.height//4
    # Linhas: costas, esquerda, frente, direita.
    for row in range(4):
        for frame in range(im.width//size):
            box = (frame*size, row*size, (frame+1)*size, (row+1)*size)
            tile = im.crop(box)
            if not tile.getbbox():
                continue
            y = tile.getbbox()[1]
            a, _, b, _ = tile.crop((0, y, size, y+5)).getbbox()
            x = (a+b)//2
            # A calça azul vira linho.
            for j in range(y+16, size):
                for i in range(size):
                    r, g, bl, alpha = tile.getpixel((i, j))
                    if alpha and abs(i-x) < 9 and bl > r*1.15 and 45 < max(r, g, bl) < 150:
                        tile.putpixel((i, j), (*tint(SHADE, (r+g+bl)//3-95), alpha))
            d = ImageDraw.Draw(tile)
            back = {1: 1, 3: -1}.get(row, 0)
            if row == 0:
                d.polygon([(x-3, y+4), (x+3, y+4), (x+4, y+12), (x-2, y+13)], LINEN, INK)
                d.line((x+1, y+6, x+1, y+11), SHADE)
            elif back:
                d.polygon([(x+2*back, y+3), (x+5*back, y+4), (x+6*back, y+11), (x+3*back, y+10)], LINEN, INK)
            else:
                d.line((x-5, y+9, x-2, y+11, x+2, y+11, x+5, y+9), INK, 3)
                d.line((x-5, y+9, x-2, y+11, x+2, y+11, x+5, y+9), LINEN)
            d.ellipse((x-5, y-4, x+5, y+4), LINEN, INK)
            d.line((x-4, y+1, x+3, y-2), SHADE)
            d.line((x-2, y+2, x+4, y), SHADE)
            d.line((x-4, y+3, x+4, y+3), SASH)
            if row == 2:
                d.point((x, y+3), '#ffcb52')
            im.paste(tile, box[:2])
    dst = CHARS/'pl_npc_leather_duna'
    im.save(dst.with_suffix('.png'))
    meta = json.loads((CHARS/'pl_npc_leather_bastiao.json').read_text())
    meta['layers'][0]['texture'] = f'res://assets/chars/{dst.name}.png'
    dst.with_suffix('.json').write_text(json.dumps(meta, indent='\t')+'\n', newline='\n')


if __name__ == '__main__':
    build()
