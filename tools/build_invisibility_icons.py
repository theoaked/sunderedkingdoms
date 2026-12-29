"""Ícones das poções de invisibilidade: os frascos comuns com um líquido pálido
e meio transparente. Execute com Python e Pillow; depois importe no Godot."""
import colorsys
from pathlib import Path
from PIL import Image

OUT = Path(__file__).resolve().parents[1]/"assets/sprites/items"
# poção -> frasco de base
FLASKS = {
    "small_invisibility_potion": "small_health_potion",
    "invisibility_potion": "health_potion",
    "large_invisibility_potion": "stamina_potion",
}
CORK_ROWS = 8  # linhas de cima do desenho: rolha e gargalo ficam como estão
RAMP = ["6d5a9c", "9a86cc", "c9b8ee", "f1eaff"]


def ramp(t):
    return tuple(int(RAMP[min(3, int(t*4))][i:i+2], 16) for i in (0, 2, 4))


def build(name, base):
    im = Image.open(OUT/f"{base}.png").convert("RGBA")
    px = im.load()
    top = im.getbbox()[1] + CORK_ROWS
    liquid = {}
    for y in range(top, 32):
        for x in range(32):
            r, g, b, a = px[x, y]
            h, s, v = colorsys.rgb_to_hsv(r/255, g/255, b/255)
            # O vidro é azul-acinzentado; o resto com cor é líquido ou reflexo.
            if a and v > 0.2 and (s > 0.45 or (s > 0.1 and not 0.4 < h < 0.7)):
                liquid[(x, y)] = v
    low, high = min(liquid.values()), max(liquid.values())
    for (x, y), v in liquid.items():
        t = (v-low)/max(0.01, high-low)
        # Fumaça: faixas claras em diagonal, que somem no meio do frasco.
        if (x+2*y) % 9 < 2:
            t = min(0.99, t+0.4)
        px[x, y] = (*ramp(t), 165 if t < 0.5 else 215)
    im.save(OUT/f"{name}.png")


if __name__ == "__main__":
    for item, flask in FLASKS.items():
        build(item, flask)
