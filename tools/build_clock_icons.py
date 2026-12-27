"""Ícones do relógio do HUD, desenhados por código.

Uso (na raiz do repo): python tools/build_clock_icons.py
Gera assets/ui/textures/clock_icons.png (4 × 20 px): sol da manhã, sol da
tarde, lua e cama. Grade de 10 px ampliada 2× como o resto da interface.
"""
import os

from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "ui", "textures", "clock_icons.png")
COLORS = {
    "o": (30, 19, 11), "y": (255, 215, 90), "w": (255, 246, 196), "g": (212, 166, 64),
    "r": (232, 122, 48), "a": (255, 178, 66), "d": (150, 62, 34),
    "m": (222, 230, 246), "b": (150, 170, 214), "s": (255, 240, 170),
    "t": (138, 90, 48), "k": (74, 46, 23), "c": (178, 58, 50), "l": (222, 98, 78), "p": (244, 236, 214),
}
SUN = """
....y.....
.y..o..y..
...oooo...
..oywyyo..
yooywyyoy.
..oyyyyoo.
..oyyygo..
...oooo...
.y..o..y..
....y.....
"""
SUNSET = """
..........
....a.....
.a.oooo.a.
..orayyo..
..oayyyo..
.aoaayyoa.
oooooooooo
kdrdrrdrdk
.kddrrddk.
..kkkkkk..
"""
MOON = """
...oooo...
..ommmo.s.
.ommoo....
ommbo.....
ommbo...s.
ommbbo....
.ommbboo..
.obmmmmmo.
..obbbbo..
...oooo...
"""
BED = """
..........
.o........
oto.......
otooooooo.
otppollllo
otppolllco
oklccccccko
okkkkkkkko
oko....oko
.o......o.
"""


def main() -> None:
    sheet = Image.new("RGBA", (80, 20))
    for i, art in enumerate([SUN, SUNSET, MOON, BED]):
        icon = Image.new("RGBA", (10, 10))
        for y, row in enumerate(art.strip("\n").split("\n")):
            for x, key in enumerate(row[:10]):
                if key != ".":
                    icon.putpixel((x, y), COLORS[key] + (255,))
        sheet.paste(icon.resize((20, 20), Image.NEAREST), (i * 20, 0))
    sheet.save(OUT)


if __name__ == "__main__":
    main()
