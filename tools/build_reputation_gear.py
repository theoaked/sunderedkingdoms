"""Gera as coleções dos intendentes. Execute py -B tools/build_reputation_gear.py."""
import json
from pathlib import Path

from PIL import Image, ImageDraw

import build_item_variants as art

DATA = Path(__file__).resolve().parents[1] / "data"
# Ordem das peças: corte I e II, guilda I e II. A defesa acompanha o equipamento
# regional, enquanto o preço cabe no pagamento da missão que libera a peça.
MODELS = [
    ("mantle", "shoulders", "arcane_mantle"),
    ("bulwark", "shield", "iron_shield"),
    ("handwraps", "gloves", "leather_gloves"),
    ("trailboots", "boots", "leather_boots"),
]
CITIES = {
    "bastiao": ("Bastião do Carvalho", "forest", "17462d 298358 86ca6c ffe487", 2, [
        ("Manto de Seiva Clara", "Fios de linho e seiva guardam o frescor da mata.", 1, 110, dict(hp_regen=.25, max_mana=8)),
        ("Escudo da Primeira Semente", "A folha no centro nasceu do carvalho do salão real.", 3, 230, dict(max_hp=16, hp_regen=.32)),
        ("Luvas da Alcateia", "O couro macio abafa o ranger da corda do arco.", 1, 60, dict(ranged_damage_pct=.025, max_stamina=5)),
        ("Botas dos Lenhadores", "Pregos curtos dão firmeza nas raízes molhadas.", 1, 110, dict(move_speed_pct=.045, stamina_regen=.35)),
    ]),
    "altarrubra": ("Altarrubra", "plains", "641734 b12c43 ef6556 ffd16a", 3, [
        ("Manto do Recolher", "As dobras vermelhas escondem pequenos sinos de bronze.", 1, 260, dict(damage_reduction_pct=.02, max_mana=12)),
        ("Escudo do Sino Mudo", "A torre em relevo foi fundida com o bronze do campanário.", 4, 520, dict(damage_reduction_pct=.03, max_hp=18)),
        ("Luvas do Arado", "Tiras de couro protegem os punhos de quem lavra a cinza.", 1, 190, dict(melee_damage_pct=.035, max_hp=12)),
        ("Botas da Escolta", "Os batedores da rota do trigo usam solas de ferro leve.", 2, 320, dict(move_speed_pct=.04, crit_chance=.025)),
    ]),
    "porto_bruma": ("Porto da Bruma", "plains", "16355d 176799 3ec3d5 9effed", 3, [
        ("Manto do Prático", "O tecido das velas guarda gotas de bruma mesmo em terra firme.", 1, 340, dict(mana_regen=.42, max_stamina=8)),
        ("Escudo da Lente de Maré", "A âncora de prata reflete o facho do farol.", 4, 660, dict(max_mana=14, cost_reduction_pct=.035)),
        ("Luvas de Atar Redes", "Nós de marinheiro reforçam os dedos de quem puxa o fio.", 1, 240, dict(crit_chance=.025, ranged_damage_pct=.03)),
        ("Botas da Travessia", "As solas sulcadas agarram as tábuas úmidas do cais.", 2, 410, dict(move_speed_pct=.05, max_stamina=14)),
    ]),
    "solmorto": ("Solmorto", "desert", "0d4c52 14857a 5ddcb7 ffe08a", 4, [
        ("Manto dos Canais", "Seda das dunas tingida nas águas do oásis.", 2, 570, dict(cost_reduction_pct=.035, mana_regen=.48)),
        ("Escudo da Chave Solar", "A pedra no centro do sol retém o calor do meio-dia.", 5, 1120, dict(magic_damage_pct=.05, max_hp=26)),
        ("Luvas dos Aguadeiros", "Palmas de fibra de tamareira seguram os odres sem esforço.", 2, 460, dict(stamina_regen=.78, max_mana=14)),
        ("Botas da Guarda Sepulta", "As fivelas douradas trazem os selos dos antigos pedágios.", 3, 730, dict(move_speed_pct=.055, damage_reduction_pct=.03)),
    ]),
    "fortefrio": ("Fortefrio", "snow", "34346f 645fae 98c9f6 e6ffff", 6, [
        ("Manto da Patrulha Pálida", "Forrado com lã de inverno, cintila sob a aurora.", 2, 990, dict(max_mana=20, damage_reduction_pct=.035)),
        ("Escudo da Escama Boreal", "Um floco de prata cobre as escamas do Wyrm Branco.", 6, 2100, dict(max_hp=42, damage_reduction_pct=.04)),
        ("Luvas dos Trenós", "Uma trama de pelo de lobo mantém a mão firme nas rédeas.", 3, 760, dict(crit_chance=.035, max_stamina=16)),
        ("Botas da Última Fogueira", "Carvão ainda morno repousa entre as duas solas.", 4, 1230, dict(move_speed_pct=.06, hp_regen=.82)),
    ]),
}

# Cada brasão ocupa nove pixels de largura no aço do escudo.
CRESTS = {
    "bastiao": ["       ##", "    #####", "  #### ##", " #### ###", " ### ### ", " ## #### ", " # ###   ", " ##      ", "#        "],
    "altarrubra": ["##  #  ##", "##  #  ##", "#########", " ####### ", "  ## ##  ", "  #####  ", "  #   #  ", " ##   ## ", "###   ###"],
    "porto_bruma": ["   ###   ", "   # #   ", "   ###   ", "  #####  ", "    #    ", "#   #   #", "##  #  ##", " ### ### ", "   ###   "],
    "solmorto": ["    #    ", " #     # ", "   ###   ", "  #####  ", "# ##### #", "  #####  ", "   ###   ", " #     # ", "    #    "],
    "fortefrio": [" #  #  # ", "# # # # #", " # ### # ", "  # # #  ", "#########", "  # # #  ", " # ### # ", "# # # # #", " #  #  # "],
}


def insignia(item, city, slot, palette):
    path = Path(art.ICON_DIR) / (item + ".png")
    icon = Image.open(path).convert("RGBA")
    d = ImageDraw.Draw(icon)
    dark, mid, light, trim = palette
    ink = "#1b1526"
    if slot == "shield":
        d.polygon([(8, 6), (23, 6), (23, 16), (16, 24), (8, 16)], dark, trim)
        for y, line in enumerate(CRESTS[city], 9):
            for x, c in enumerate(line, 12):
                if c == "#":
                    d.point((x, y), trim)
    elif slot == "shoulders":
        for dx in (0, 1):
            d.line([(2+dx, 21), (8+dx, 24), (12+dx, 14)], trim)
            d.line([(29-dx, 21), (23-dx, 24), (19-dx, 14)], trim)
        d.polygon([(12, 11), (15, 8), (19, 11), (15, 15)], trim, ink)
        d.polygon([(14, 11), (15, 10), (17, 11), (15, 13)], mid)
        d.point((15, 11), "#fffbea")
    else:
        for x, y in ([(9, 21), (22, 21)] if slot == "gloves" else [(10, 11), (22, 12)]):
            d.rectangle((x-4, y-2, x+4, y+2), dark, ink)
            d.line((x-3, y-1, x+3, y-1), light)
            d.rectangle((x-1, y-1, x+1, y+1), mid, trim)
            d.point((x-1, y-1), "#fffbea")
    icon.save(path)


def main():
    items, shops, layers = {}, {}, {}
    for city, (name, biome, colors, magic, pieces) in CITIES.items():
        palette = ["#" + c for c in colors.split()]
        for index, ((prefix, slot, base), (title, lore, defense, price, mods)) in enumerate(zip(MODELS, pieces, strict=True)):
            key = prefix + "_" + city
            faction = ("court_" if index < 2 else "market_guilda_") + city
            rank = index % 2 + 1
            equip = dict(slot=slot, defense=defense)
            if slot == "shoulders":
                equip["magic_power"] = magic
            if slot == "shield":
                equip["weapon_type"] = "shield"
            items[key] = dict(name=title, description=lore, type=slot, stack=False, value=price//2,
                              faction=faction, biome=biome, rarity="rare" if rank == 2 else "uncommon",
                              equip=equip, effects=[dict(type="passive", mods=mods)])
            label = "Tesouro da corte" if index < 2 else "Arsenal da guilda"
            shop = shops.setdefault("rank_" + faction, dict(name=label + " · " + name, sell_price_ratio=.5, stock=[]))
            shop["stock"].append(dict(item_id=key, price=price, rank=rank))
            spec = dict(base=base, ramp=["#120f20", *palette], gray_ramp=["#130f23", *palette[:3], "#fff9ea"])
            layers[key] = art.build_variant(key, spec)
            assert layers[key]["pl"] == ["plb_" + key]
            insignia(key, city, slot, palette)
    art.save_appearance(layers)
    for folder, rows in (("items", items), ("shops", shops)):
        (DATA / folder / "reputacao.json").write_text(json.dumps(rows, ensure_ascii=False, indent="\t") + "\n", encoding="utf8", newline="\n")
    # As ofertas dos postos 3 a 6 entram nos mesmos catálogos.
    import build_rank_gear
    build_rank_gear.main()


if __name__ == "__main__":
    main()
