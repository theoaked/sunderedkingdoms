"""Peças dos postos 3 a 6 das dez instituições (livro da lore, caps. 53 a 62).

    py -B tools/build_rank_gear.py            itens, ofertas, ícones e camadas
    py -B tools/build_rank_gear.py --data     só data/items e data/shops
    py -B tools/build_rank_gear.py --preview <pasta>   grava também uma prévia

Os postos 1 e 2 são de build_reputation_gear.py, que chama este no fim. Mexeu
num número ou texto? Mude aqui e rode: o JSON é gerado. O formato dos efeitos
está em scripts/combat/item_effects.gd e item_triggers.gd.
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

import build_item_variants as art
from build_reputation_gear import CITIES, DATA
from build_ring_icons import EDGE, METAL

ICONS = Path(art.ICON_DIR)
APPEARANCE = DATA / "appearance" / "itens.json"
INK = "#1b1526"


def passive(**mods):
    return dict(type="passive", mods=mods)


def on(event, do, cooldown=0, **rules):
    out = dict(type="trigger", on=event, **rules, do=do)
    if cooldown:
        out["cooldown"] = cooldown
    return out


# Cada peça: id, posto, espaço, nome, detalhe, preço, defesa, poder mágico,
# efeitos, base do desenho, rampa (escuro → claro), rampa dos metais e motivo.
# A defesa dos cintos é a dos cintos da mesma região; o resto vem do livro.
G = {
    "court_bastiao": [
        ("belt_fallen_marker", 3, "belt", "Cinto do Marco Deitado", "A fivela é uma carroça apontando para o lado errado.", 310, 1, 0,
         [passive(max_hp=14), on("rooted", dict(shorten_pct=.3), 25, in_combat=True, once=True)],
         "leather_belt", "1a2a1c 2f5a34 4f8a48 8cbf6a", "4a3a1c 8a6a2c d0a848 ffe89a", "cart"),
        ("ring_seven_winters", 4, "ring", "Anel dos Sete Invernos", "Há sete círculos no aro e só seis na sombra.", 440, 0, 0,
         [passive(max_mana=12), on("safe", dict(mana=2), after=7)],
         "ring", "steel", "1d5a4a 49a886 a4e8c8 f0fff4", "seven"),
        ("helm_open_canopy", 5, "helmet", "Elmo da Copa Aberta", "Os recortes deixam passar as abelhas da Anciã.", 610, 3, 0,
         [dict(type="while", hp_below=.5, mods=dict(healing_received_pct=.08))],
         "iron_helmet", "16321f 2a6b3c 58a550 b2dc7c", "17462d 2f8a4f 86ca6c ffe487", "canopy"),
        ("plate_four_saplings", 6, "armor", "Couraça das Quatro Mudas", "Um ramo de cada portão, enxertado na mesma peça.", 850, 5, 0,
         [on("hurt", dict(barrier=22, time=5), 45, hp_below=.3)],
         "plate_armor", "12301f 1f5a38 3f8f55 9fd382", "173a26 2b7048 62ad68 d6f0a4", "saplings"),
    ],
    "market_guilda_bastiao": [
        ("belt_five_triggers", 3, "belt", "Cinto dos Cinco Gatilhos", "Bia exige que o aprendiz saiba desmontar a fivela de olhos fechados.", 180, 1, 0,
         [passive(max_stamina=8, ranged_damage_pct=.03)],
         "leather_belt", "24170f 4a3220 7a5634 ab8250", "3c4238 6d7a66 a9b89c eaf4d8", "triggers"),
        ("hood_fifth_light", 4, "helmet", "Capuz da Quinta Luz", "O forro reflete a luz de uma fogueira escondida.", 280, 2, 0,
         [dict(type="strike", full_hp=True, pct=.08)],
         "ranger_hood", "1a2420 2f4438 4c6a50 7d9a70", None, "ember"),
        ("ring_patrol_pair", 5, "ring", "Elo da Dupla de Ronda", "Cada anel tem a metade de uma palavra.", 410, 0, 0,
         [passive(crit_chance=.02), dict(type="while", ally_near=96, share=True, mods=dict(move_speed_pct=.02))],
         "ring", "gold", "1f5a34 4f9a4c 9ad86c e8ffb0", "pair"),
        ("coat_homecoming", 6, "armor", "Casaco do Regresso", "Dois bolsos internos para devolver as talhas.", 590, 4, 0,
         [on("dash", dict(stamina=5), 8, roll=True)],
         "ash_wanderer_coat", "1d2418 3a4a2c 667546 a5a86c", "2b1c12 5a3c24 946a3e d6a868", "pockets"),
    ],
    "court_altarrubra": [
        ("ring_tenth_hour", 3, "ring", "Anel da Décima Hora", "O interior do aro guarda os nós da corda do sino.", 690, 0, 0,
         [passive(max_hp=18), on("hit", dict(mods=dict(skill_cost_pct=.1), time=6, until="skill"), every=10)],
         "ring", "gold", "641734 b12c43 ef6556 ffd16a", "bell"),
        ("sash_miller", 4, "belt", "Faixa da Moleira", "Dalva pesou a fivela diante das duas viúvas.", 890, 1, 0,
         [passive(max_stamina=14, healing_received_pct=.05)],
         "leather_belt", "4a2418 8a4a2c c88a50 f2cf92", "4a4440 8a827a c4bcb0 f8f2e2", "millstone"),
        ("helm_witness", 5, "helmet", "Elmo da Testemunha", "A viseira abre por dentro. Inês fez questão disso.", 1180, 4, 0,
         [passive(stun_resist_pct=.12)],
         "iron_helmet", "3a0f22 7a1f34 b83c48 f08a6a", "4a1226 8c2338 cf5a52 ffd49a", "visor"),
        ("jerkin_wire_handle", 6, "armor", "Gibão da Alça de Arame", "Por ordem de Dália, as duas pontas ficam dobradas para dentro.", 1560, 7, 0,
         [on("potion", dict(barrier=28, time=4), 30)],
         "leather_armor", "35101c 74203a b23a48 e27a5c", "4a3a24 8a6a34 d2aa54 fff0a8", "wire"),
    ],
    "market_guilda_altarrubra": [
        ("belt_first_sheaf", 3, "belt", "Cinto do Primeiro Feixe", "A palha é da parte guardada para os que ainda vão nascer.", 460, 1, 0,
         [passive(max_hp=16, melee_damage_pct=.03)],
         "leather_belt", "2a1f1a 54443a 86725c bda784", "5a3a14 a8741f e2b440 fff0a0", "sheaf"),
        ("ring_hot_furrow", 4, "ring", "Anel do Sulco Quente", "O metal esquenta quando o trigo amadurece.", 650, 0, 0,
         [passive(crit_chance=.03), on("hit", dict(stamina=3), 5, crit=True)],
         "ring", "obsidian", "7a1c14 d2441c ff8a2c ffe27a", "furrow"),
        ("pants_scarecrow", 5, "legs", "Calças do Espantalho", "Os remendos têm a forma de pequenas asas pretas.", 880, 3, 0,
         [passive(slow_resist_pct=.1)],
         "cloth_pants", "3a2a16 6e5228 a88640 dcbc6a", None, "wings"),
        ("plate_last_harvest", 6, "armor", "Peitoral da Última Ceifa", "O bolso quadrado acomoda a primeira fatia da festa.", 1220, 6, 0,
         [on("hit", dict(heal_pct=.04), 12, kill=True)],
         "plate_armor", "2a2426 544a4c 8a7c78 c8b8a8", "2c2528 5e5252 9c8c84 e6d8c0", "scythe"),
    ],
    "court_porto_bruma": [
        ("belt_royal_pilot", 3, "belt", "Cinturão do Prático Real", "O apito é de prata maciça e não tem abertura.", 840, 1, 0,
         [passive(max_mana=16, move_speed_pct=.03)],
         "leather_belt", "101f42 1c4478 2c74a8 62b6d4", "4a5468 8a98ac c8d6e2 ffffff", "whistle"),
        ("ring_quarantine", 4, "ring", "Sinete da Quarentena", "O rosto do rei olha para o mar.", 1100, 0, 0,
         [passive(magic_damage_pct=.04), on("healed", dict(cure="poison"), 30)],
         "ring", "steel", "0f3a5a 1f7a9a 5ac8d4 d8fbff", "profile"),
        ("circlet_veiled_light", 5, "helmet", "Diadema da Luz Encoberta", "Uma lâmina de latão cobre o cristal ao menor toque.", 1460, 4, 5,
         [passive(cost_reduction_pct=.03)],
         "crimson_tiara", "4a3414 8a6420 cf9a34 ffe08a", "123a66 1f7fb0 52d0e4 e0ffff", "lantern"),
        ("coat_dry_ledger", 6, "armor", "Casaca do Livro Seco", "As costuras seguem a caligrafia de Alda.", 1960, 7, 0,
         [on("spend", dict(mana=8), 15, every=60, in_combat=True)],
         "mage_robe", "0e1a3a 1c3c6e 2f6ca0 74b8d8", "5a4420 a07a34 dcb860 fff2b8", "ledger"),
    ],
    "market_guilda_porto_bruma": [
        ("sash_lower_deck", 3, "belt", "Faixa do Convés Baixo", "Marejada a usa para prender as mangas antes de remar.", 550, 1, 0,
         [passive(max_stamina=12, ranged_damage_pct=.04)],
         "rope_belt", "143040 24607a 4a9ab0 a8e0e0", None, "knot"),
        ("ring_three_houses", 4, "ring", "Argola das Três Casas", "A marca de cada família ocupa um terço do aro.", 790, 0, 0,
         [passive(crit_chance=.03), on("hit", dict(stamina=6), 12, targets=3, within=5)],
         "ring", "copper", "16355d 176799 3ec3d5 9effed", "thirds"),
        ("pants_blue_boat", 5, "legs", "Calças do Bote Azul", "Um pedaço da vela serve de forro.", 1090, 4, 0,
         [on("dash", dict(mods=dict(move_speed_pct=.08), time=2), 8)],
         "leather_pants", "12264a 1f4a80 3a80b4 80c4dc", None, "sail"),
        ("jacket_sewn_star", 6, "armor", "Jaqueta da Estrela Cosida", "O último ponto do bordado pertence a quem veste a peça.", 1490, 6, 0,
         [dict(type="strike", projectile=True, still=2, pct=.12, cooldown=5)],
         "ash_wanderer_coat", "141c30 283a58 48648a 8aa8c4", "1c2438 38507a 6a90b8 c0dcec", "star"),
    ],
    "court_solmorto": [
        ("belt_three_sluices", 3, "belt", "Cinto das Três Comportas", "A lingueta desliza entre três encaixes de barro.", 1360, 1, 0,
         [passive(max_mana=22, mana_regen=.45)],
         "leather_belt", "0c3a40 146a68 2aa08e 7ee0c0", "5a2a18 a8562c d88a4c ffd49a", "sluices"),
        ("ring_word_thirst", 4, "ring", "Anel da Palavra Sede", "Uma gota escura corre por baixo do esmalte.", 1740, 0, 0,
         [passive(magic_damage_pct=.05), dict(type="while", mana_below=.25, mods=dict(cost_reduction_pct=.05))],
         "ring", "gold", "0d4c52 14857a 5ddcb7 ffe08a", "drop"),
        ("crown_fired_clay", 5, "helmet", "Coroa de Barro Cozido", "Daro gravou um polegar no lugar da pedra preciosa.", 2280, 5, 6,
         [passive(max_hp=20)],
         "forgotten_pharaoh_crown", "4a1e12 8a3e22 c8703c f4b47a", None, "thumb"),
        ("robe_kept_name", 6, "armor", "Veste do Nome Guardado", "A fita da gola pode ser bordada ou permanecer vazia.", 2990, 9, 0,
         [on("heal_cast", dict(barrier=38, time=5), 20)],
         "shadow_robe", "0a2e36 125a5c 249084 6cd4b4", "7a5420 c8922e ffd666 fff6bc", "ribbon"),
    ],
    "market_guilda_solmorto": [
        ("belt_fair_jar", 3, "belt", "Cinto do Jarro Justo", "Os pesos do mestre ficam à vista de quem bebe.", 970, 1, 0,
         [passive(max_stamina=18, healing_received_pct=.04)],
         "leather_belt", "1e2a34 34505c 56808a 94bcc0", "4c3a28 8c7048 c8a870 fff0c0", "jar"),
        ("ring_seventh_camel", 4, "ring", "Aro do Sétimo Camelo", "Um guizo abafado com lã de caravana.", 1320, 0, 0,
         [passive(max_hp=24), on("crit_taken", dict(mods=dict(damage_reduction_pct=.12), time=3), 25)],
         "ring", "jade", "5a3014 a8662c dca050 ffe8a8", "camel"),
        ("helm_boundary_stone", 5, "helmet", "Elmo da Pedra do Limite", "A abertura lateral permite ouvir os dois lados de uma conversa.", 1820, 5, 0,
         [on("block", dict(stamina=6), 6)],
         "iron_helmet", "33291e 665440 9c8664 d8c69c", "3a3024 74624a b09a74 ecdcb0", "ear"),
        ("mail_open_grate", 6, "armor", "Cota da Grade Aberta", "A malha forma uma abertura do tamanho de uma mão.", 2490, 9, 0,
         [on("hurt", dict(heal_pct=.08, over=4), 45, hp_below=.25, once=True)],
         "chain_mail", "2c3a34 5a6e5c 9aaa84 e0dcae", "263830 4e6858 8ea688 e6e4ba", "grate"),
    ],
    "court_fortefrio": [
        ("belt_blue_door", 3, "belt", "Cinturão da Porta Azul", "Ingrid escolheu a cor da fivela sem consultar a rainha.", 2540, 2, 0,
         [passive(max_hp=35, healing_received_pct=.05)],
         "leather_belt", "4a4a60 84869c b8bccc eef0f8", "3a4a7a 6e8ab8 a8c8e8 ffffff", "door"),
        ("ring_struck_hour", 4, "ring", "Anel da Hora Riscada", "Por um instante ao amanhecer, a gravação fica legível.", 3250, 0, 0,
         [passive(max_mana=24), on("stun_end", dict(barrier=36, time=4), 24)],
         "ring", "steel", "34346f 645fae 98c9f6 e6ffff", "clock"),
        ("helm_second_sun", 5, "helmet", "Elmo do Segundo Sol", "A luz atravessa uma escama partida ao meio.", 4190, 7, 7,
         [passive(damage_reduction_pct=.04)],
         "runic_horned_helm", "2c2f66 5458a0 86a4dc d8f4ff", "34346f 645fae 98c9f6 f4ffff", "sun"),
        ("plate_two_birthdays", 6, "armor", "Armadura dos Dois Aniversários", "A parteira fez dois pontos azuis sobre o coração.", 5560, 12, 0,
         [on("healed", dict(echo=.25, after=3), 24, direct=True, hp_below=.4)],
         "white_wyrm_scale", "3a3f74 6a78b0 a4bce4 f6ffff", "363c72 6a78b0 a4bce4 f6ffff", "stitches"),
    ],
    "market_guilda_fortefrio": [
        ("belt_loaded_die", 3, "belt", "Cinto do Dado Viciado", "Os seis lados mostram a mesma face.", 1650, 2, 0,
         [passive(max_stamina=20), dict(type="strike", every=6, crit=.06)],
         "leather_belt", "23263a 454c68 727c9c aab8d0", "505464 8c92a4 c8ccd8 ffffff", "die"),
        ("ring_double_ration", 4, "ring", "Sinete da Ração Dupla", "A tampa esconde uma migalha do pão de Torvald.", 2260, 0, 0,
         [passive(max_hp=32), on("potion", dict(stamina=8), 20)],
         "ring", "copper", "5a3418 a86a34 dca45c ffe6ac", "bread"),
        ("greaves_silent_round", 5, "legs", "Perneiras da Ronda Surda", "Carvão nos joelhos, neve nas bainhas.", 3080, 6, 0,
         [passive(move_speed_pct=.05, root_resist_pct=.15)],
         "cloth_pants", "242840 464e74 7480a8 b4c4dc", None, "coal_snow"),
        ("mail_second_toll", 6, "armor", "Cota do Segundo Toque", "Duas lâminas de osso vibram juntas no peito.", 4350, 11, 0,
         [dict(type="strike", after_dodge=3, repeat=.2, cooldown=10)],
         "ranger_mail", "1e2440 3c4a78 6884b0 b4d4ec", "30385c 5c70a0 a0bcdc f4ffff", "bones"),
    ],
}

# Cores dos motivos. Letras em comum; cada desenho pode trocar as suas.
PAINT = {
    "#": INK, "w": "#fffbea", "W": "#c8d4e4", "g": "#f6c453", "G": "#a86a20", "y": "#fff2a8",
    "r": "#d2413e", "R": "#7a1c2c", "b": "#4aa6e8", "B": "#1f4a90", "c": "#9ef0ff",
    "e": "#76c45a", "E": "#2a6b3c", "o": "#ff8a2c", "O": "#c2401c", "t": "#c8703c", "T": "#7a3a20",
    "s": "#c8d0dc", "S": "#6a7284", "k": "#33262c", "p": "#e0b080", "P": "#9a6a3c",
}
# Motivo → (posição do canto no ícone, linhas). Ponto = transparente.
MARKS = {
    "cart": ((8, 8), [
        "...............",
        "..#########....",
        ".#GGGGGGGGG#...",
        ".#gygygygyg###.",
        ".#gGgGgGgGgGGG#",
        ".#gggggggggg##.",
        "..####gg####...",
        "..#ww#..#ww#...",
        "..#wG#..#wG#...",
        "...##....##...."]),
    "triggers": ((6, 13), [
        ".##.##.##.##.##.",
        "#sw#sw#sw#sw#sw#",
        "#sS#sS#sS#sS#sS#",
        "#S##S##S##S##S#.",
        "#sS#sS#sS#sS#sS#",
        ".##.##.##.##.##."]),
    "millstone": ((10, 7), [
        "...######...",
        ".##ssssWW##.",
        ".#sWsSsSss#.",
        "#sSssssssSs#",
        "#sss####sss#",
        "#sSs#TT#sSs#",
        "#sSs#TT#sSs#",
        "#sss####sss#",
        "#sSssssssSS#",
        ".#sSsSsSsS#.",
        ".##SSSSSS##.",
        "...######..."]),
    "sheaf": ((10, 6), [
        ".#g#.#g#.#g#",
        "#gyg#gyg#gyg",
        "#Ggg#gyg#ggG",
        ".#Ggggygggg#",
        "..#GggygG##.",
        "..##rrrr#...",
        "..#RRRRR#...",
        "..#GggygG#..",
        ".#GgGgygGg#.",
        "#Gg#GggG#gG#",
        ".##.####.##."]),
    "whistle": ((6, 9), [
        ".................",
        ".########..###...",
        "#wwwwwwww##ws##..",
        "#sssssssss##sS#..",
        "#sWWWWWWsssssS##.",
        "#SSSSSS#sswwssSS#",
        ".######.#swWWssS#",
        "........#ssWWssS#",
        "........#SssssSS#",
        ".........#SSSSS#.",
        "..........#####.."]),
    "knot": ((9, 7), [
        "..###....###..",
        ".#wpp#..#ppw#.",
        "#wp##p##p##pw#",
        "#p#..#wp#..#p#",
        "#pp###pp###pP#",
        ".#PpppwppppP#.",
        "..###pPPp###..",
        ".....#pp#.....",
        "....#pPPp#....",
        "...#pP##Pp#...",
        "...#P#..#P#..."]),
    "sluices": ((7, 7), [
        "################",
        "#tptt#tptt#tptt#",
        "#t##t#t##t#t##t#",
        "#t#c#t#b##t#b#t#",
        "#t#cc#t#b#t#b#t#",
        "#t#bb#t#B#t#B#t#",
        "#t##t#t##t#t##t#",
        "#TTTT#TTTT#TTTT#",
        "################",
        ".#gggggggggggg#.",
        "..############.."]),
    "jar": ((11, 6), [
        "..######..",
        "..#pppT#..",
        "...#tT#...",
        ".###tT###.",
        "#p#ppttT#T",
        "##ppttttT#",
        "#ppggggtT#",
        "#pttttttT#",
        ".#ptttTT#.",
        "..#tTTT#..",
        "..######.."]),
    "door": ((10, 5), [
        "...######...",
        "..#wsssss#..",
        ".#ws####ss#.",
        "#ws#bbbb#sS#",
        "#s#bBbbBb#S#",
        "#s#bBbbBb#S#",
        "#s#bbbbbb#S#",
        "#s#bBbbBg#S#",
        "#s#bBbbBb#S#",
        "#s#bbbbbb#S#",
        "#sSSSSSSSSS#",
        "############"]),
    "die": ((9, 6), [
        "......##.....",
        "....##ww##...",
        "..##wwkkww##.",
        "##wwwwkkwwww#",
        "#s#wwwwwwww##",
        "#sss#wwww#SS#",
        "#sssss##SSSS#",
        "#sskks#SkkSS#",
        "#sskks#SkkSS#",
        ".#ssss#SSSS#.",
        "..##ss#SS##..",
        "....#####...."]),
    # Anéis: o motivo cobre a cravação.
    "bell": ((8, 0), [
        "......##......",
        "....##gG##....",
        "...#yyggGG#...",
        "..#yyygggGG#..",
        "..#yygggGGG#..",
        "..#yygggGGG#..",
        "..#yygggGGG#..",
        ".#yyyggggGGG#.",
        "#rrrrrrrrrrRR#",
        "#yyyggggggGGG#",
        ".####ggGG####.",
        ".....####....."]),
    "profile": ((8, 0), [
        "..##########..",
        ".#bbbbbbbbbb#.",
        "#bbgbgbgbbBBB#",
        "#bbgggggbbBBB#",
        "#bbwwwwwbbBBB#",
        "#bbwwwkwwbBBB#",
        "#bbwwwwwwwBBB#",
        "#bbswwwwbbBBB#",
        "#bbbsww#ccBcB#",
        "#bsssswbBccBc#",
        ".#sssssbccBc#.",
        "..##########.."]),
    "drop": ((10, 0), [
        "....##....",
        "...#cc#...",
        "...#cb#...",
        "..#cebb#..",
        ".#ccebbB#.",
        ".#ce##bB#.",
        "#cee##ebB#",
        "#ce####bB#",
        "#ee####BB#",
        ".#ee##BB#.",
        "..######.."]),
    "camel": ((6, 0), [
        "............####.",
        ".....##....#pwkp#",
        "....#ww#...#pppp#",
        "...#wppp##.#pP##.",
        "..#wppppPP##pP#..",
        ".#wpppppppPppP#..",
        "#ppppppppppppP#..",
        "#p#pppppppPPP#...",
        "#P#pPPPPPPpP##...",
        ".##pP#..#pP#pP#..",
        "..#pP#..#pP#pP#..",
        "..#pP#..#pP#pP#..",
        "..#PP#..#PP#PP#..",
        "...##....##.##..."]),
    "clock": ((8, 0), [
        "....######....",
        "..##wwBBww##..",
        ".#wwwwwwwwwr#.",
        ".#wwwwBwwwrr#.",
        "#wwwwwBwwrrww#",
        "#BwwwwBwrrwwB#",
        "#BwwwwBrrBwwB#",
        "#wwwwwrrwwBww#",
        ".#wwwrrwwwww#.",
        ".#wwrrwwwwww#.",
        "..##rwBBww##..",
        "....######...."]),
    "bread": ((8, 1), [
        "...########...",
        ".##pppppppp##.",
        "#ppwppwppwppt#",
        "#pwptwptwptwt#",
        "#pppppppppptt#",
        "#tpptppttpttT#",
        "#TttttttttttT#",
        ".##TTTTTTTT##.",
        "...########..."]),
    # Elmos.
    "canopy": ((10, 6), [
        ".....#.....",
        "....#y#....",
        "...#yey#...",
        "...#eEe#...",
        "..#y#e#y#..",
        ".#eE#e#Ee#.",
        ".#eEe#eEe#.",
        "..#EeeeE#..",
        "...##E##..."]),
    "ember": ((11, 12), [
        "....oo....",
        "...oyyo...",
        "..OoyyoO..",
        "..OoywoO..",
        "..OOooOO..",
        "...OOOO..."]),
    "visor": ((9, 9), [
        "..###########..",
        ".#ggyyyyyyggg#.",
        "#gG#########Gg#",
        "#G#kk#kk#kk##G#",
        ".##kk#kk#kk###.",
        "..#gg#gg#gg#...",
        "...########...."]),
    "lantern": ((11, 7), [
        "....##....",
        "..##gg##..",
        ".#gggyyG#.",
        "#gg####GG#",
        "#g#ccwb#G#",
        "##ccwwbb##",
        ".#cbbbbB#.",
        "..#bbBB#..",
        "...#BB#...",
        "....##...."]),
    "thumb": ((11, 14), [
        "..#####..",
        ".#ptptp#.",
        "#pT###Tp#",
        "#t#ppp#t#",
        "#t#pTp#t#",
        "#t#pTp#t#",
        ".#t#p#t#.",
        "..#####.."]),
    "ear": ((4, 13), [
        ".######.",
        "#gyyygG#",
        "#y#kk#G#",
        "#g#kkk##",
        "#y#kk#G#",
        "#ggggGG#",
        ".######."]),
    "sun": ((10, 12), [
        "....#.#.....",
        "..##y#y##...",
        ".#yyw#wyg#..",
        ".#yww#wwg#..",
        "#yywy#ywgG#.",
        ".#gyy#ygG#..",
        ".#ggy#gGG#..",
        "..##g#G##...",
        "....#.#....."]),
    # Armaduras.
    "saplings": ((8, 8), [
        ".#e#.......#e#.",
        "#eEe#.....#eEe#",
        ".#E#.......#E#.",
        "..#...###...#..",
        ".....#yyg#.....",
        ".....#ygG#.....",
        "......###......",
        ".#e#.......#e#.",
        "#eEe#.....#eEe#",
        ".#E#.......#E#.",
        "..#.........#.."]),
    "pockets": ((8, 18), [
        "#####.....#####",
        "#ppp#.....#ppp#",
        "#PPP#.....#PPP#",
        "#PwP#.....#PwP#",
        "#PPP#.....#PPP#",
        "#####.....#####"]),
    "wire": ((9, 9), [
        "...########..",
        "..#wsssssSS#.",
        ".#ws######sS#",
        ".#s#......#s#",
        ".#s#......#s#",
        ".#sS#....#sS#",
        "..#sS#..#sS#.",
        "...#s#..#s#..",
        "..##s####s##.",
        ".#g#sg##gs#g#",
        ".#ggGG##GGgg#",
        "..####..####."]),
    "scythe": ((7, 6), [
        "....######.......",
        "..##wwWWss##.....",
        ".#wW####sSSg#....",
        "#wW#....##Gg#....",
        "#W#......#gG#....",
        ".#......#gG#.....",
        "........#gG#.....",
        ".......#gG#.#####",
        ".......#gG#.#ppp#",
        "......#gG#..#pwP#",
        "......#gG#..#PPP#",
        ".......##...#####"]),
    "ledger": ((9, 12), [
        "#############",
        "#wwwww#wwwww#",
        "#wSSSw#wSSSw#",
        "#wwwww#wwwww#",
        "#wSSww#wSSSw#",
        "#wwwww#wwwww#",
        "#wSSSw#wSSww#",
        "#ggggg#ggggg#",
        ".####r#r####.",
        ".....#r#....."]),
    "star": ((9, 9), [
        "......#......",
        ".....#w#.....",
        ".....#y#.....",
        "....#wyg#....",
        "#####yyy#####",
        ".#wyyywyyyg#.",
        "..##yyyyg##..",
        "...#yywyg#...",
        "..#wyg#yyg#..",
        "..#yg#.#gg#..",
        ".#g##...##g#.",
        ".##.......##."]),
    "ribbon": ((10, 7), [
        "############",
        "#wwwwwwwwww#",
        "#gyyyyyyyyg#",
        "####yggy####",
        "...#gGGg#...",
        "..#yg##gy#..",
        "..#gG##Gg#..",
        ".#yg#..#gy#.",
        ".#g#....#g#.",
        "..#......#.."]),
    "grate": ((10, 9), [
        "############",
        "#gyyggyyggG#",
        "#g#k#kk#k#G#",
        "#y#k#kk#k#G#",
        "#gggGggGggG#",
        "#y#k#kk#k#G#",
        "#g#k#kk#k#G#",
        "#gggGggGggG#",
        "#g#k#kk#k#G#",
        "#GGGGGGGGGG#",
        "############"]),
    "stitches": ((13, 11), [
        ".###..###.",
        "#cbB##cbB#",
        "#bcb##bcb#",
        "#Bbc##Bbc#",
        ".###..###."]),
    "bones": ((7, 8), [
        "##...........##.",
        "#ww#.......#ww#.",
        "#www#.....#www#.",
        ".#wWw#...#wWw#..",
        "..#wWw#.#wWw#...",
        "...#wWw#wWw#....",
        "....#wW#Ww#.....",
        "....#gg#gg#.....",
        "...#gG#.#Gg#....",
        "..#wS#...#Sw#...",
        "..#SS#...#SS#...",
        "...##.....##...."]),
    # Calças.
    "wings": ((8, 10), [
        ".######.........",
        "#yppppy#........",
        "#pkppkp#........",
        "#kkkkkk#........",
        "#pkkkkp#........",
        "#yp##py#........",
        ".######.........",
        "........######..",
        ".......#yppppy#.",
        ".......#pkppkp#.",
        ".......#kkkkkk#.",
        ".......#pkkkkp#.",
        ".......#yp##py#.",
        "........######.."]),
    "sail": ((17, 12), [
        "...#......",
        "..#w#.....",
        "..#ww#....",
        "..#www#...",
        "..#wwWs#..",
        "..#wwWss#.",
        "..#######.",
        ".#bbbbbb#.",
        "..#BBBB#..",
        "...####..."]),
    "coal_snow": ((7, 13), [
        "..####...####...",
        ".#kkkk#.#kkkk#..",
        ".#kSkk#.#kSkk#..",
        ".#kkkk#.#kkkk#..",
        "..####...####...",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "#wwwww#.#wwwww#.",
        "#WwwWw#.#wWwwW#."]),
}


def ramp(text):
    return ["#" + c for c in text.split()]


def stamp(icon, mark, colors=()):
    """Desenha o motivo; o que está fora do ícone é cortado."""
    paint = {**PAINT, **dict(colors)}
    (left, top), rows = MARKS[mark]
    for y, row in enumerate(rows, top):
        for x, c in enumerate(row, left):
            if c != "." and 0 <= x < 32 and 0 <= y < 32:
                icon.putpixel((x, y), tuple(int(paint[c][i:i + 2], 16) for i in (1, 3, 5)) + (255,))


def ring_icon(metal, gem, mark):
    m = ["#" + c for c in METAL[metal]]
    gem = ramp(gem)
    icon = Image.new("RGBA", (32, 32))
    d = ImageDraw.Draw(icon)
    box = (3, 7, 28, 30)

    def band(x0, y0, x1, y1, tones, start=0, end=360):
        for i, tone in enumerate([EDGE, tones[1], tones[2], tones[3], tones[4], tones[2], EDGE]):
            d.arc((x0 + i * .8, y0 + i * .8, x1 - i * .8, y1 - i * .8), start, end, fill=tone, width=2)

    if mark == "pair":
        # Dois aros enlaçados, um de ouro e um de prata.
        steel = ["#" + c for c in METAL["steel"]]
        band(1, 8, 20, 27, m)
        band(11, 8, 30, 27, steel)
        band(1, 8, 20, 27, m, 300, 20)
        return icon
    if mark == "thirds":
        houses = ("742827 a83a34 e0604c ff9a70 ffd8b0", "1c3c70 235cbb 4a94dc 87d0ff e0f8ff", "4a3a14 9a7420 d8aa38 ffe070 fffbd0")
        for i, tones in enumerate(houses):
            band(2, 3, 29, 30, ramp(tones), 150 + 120 * i, 270 + 120 * i)
        for x, y in ((3, 10), (26, 10), (14, 25)):
            d.rectangle((x, y, x + 4, y + 4), m[4], EDGE)
            d.point((x + 2, y + 2), m[0])
        return icon
    band(*box, m)
    if mark == "seven":
        for x, y in ((3, 14), (5, 8), (10, 4), (15, 2), (20, 4), (24, 8), (26, 14)):
            d.ellipse((x - 1, y - 1, x + 4, y + 4), gem[1], EDGE)
            d.rectangle((x + 1, y, x + 2, y + 1), gem[3])
            d.point((x + 2, y + 2), gem[2])
        return icon
    if mark == "furrow":
        # O sulco aceso corre pela frente do aro.
        d.arc((3, 7, 28, 30), 10, 170, fill=EDGE, width=7)
        d.arc((4, 8, 27, 29), 10, 170, fill=gem[0], width=5)
        d.arc((5, 9, 26, 28), 10, 170, fill=gem[2], width=3)
        d.arc((6, 10, 25, 27), 25, 155, fill=gem[3], width=1)
        for x, y in ((8, 3), (15, 1), (22, 4)):
            d.line((x, y, x, y + 2), gem[2])
        return icon
    stamp(icon, mark)
    return icon


def build_art(key, base, colors, metal, mark):
    """Ícone com o motivo da peça e camadas vestidas na mesma paleta."""
    if base == "ring":
        ring_icon(colors, metal, mark).save(ICONS / (key + ".png"))
        return {}
    spec = dict(base=base, ramp=["#120f20", *ramp(colors)])
    if metal:
        spec["gray_ramp"] = ["#130f23", *ramp(metal)]
    layers = art.build_variant(key, spec)
    path = ICONS / (key + ".png")
    icon = Image.open(path).convert("RGBA")
    stamp(icon, mark)
    icon.save(path)
    return layers


def build_data():
    items = {}
    path = DATA / "shops" / "reputacao.json"
    shops = json.loads(path.read_text(encoding="utf8"))
    for faction, pieces in G.items():
        city = faction.removeprefix("court_").removeprefix("market_guilda_")
        stock = [e for e in shops["rank_" + faction]["stock"] if e["rank"] <= 2]
        for key, rank, slot, name, detail, price, defense, magic, effects, *_ in pieces:
            equip = dict(slot=slot)
            if defense:
                equip["defense"] = defense
            if magic:
                equip["magic_power"] = magic
            items[key] = dict(name=name, description=detail, type=slot, stack=False, value=price // 2,
                              faction=faction, biome=CITIES[city][1], rarity="epic" if rank >= 5 else "rare",
                              equip=equip, effects=effects)
            stock.append(dict(item_id=key, price=price, rank=rank))
        shops["rank_" + faction]["stock"] = stock
    for file, rows in ((DATA / "items" / "reputacao_alta.json", items), (path, shops)):
        file.write_text(json.dumps(rows, ensure_ascii=False, indent="\t") + "\n", encoding="utf8", newline="\n")


def preview(folder):
    """Ícone a 1x e 4x e o boneco vestido, de frente e de lado."""
    pieces = [p for rows in G.values() for p in rows]
    sheet = Image.new("RGBA", (4 * 330, 10 * 150), (60, 56, 66, 255))
    d = ImageDraw.Draw(sheet)
    for n, (key, rank, _slot, name, *_) in enumerate(pieces):
        x, y = n % 4 * 330, n // 4 * 150
        icon = Image.open(ICONS / (key + ".png"))
        sheet.alpha_composite(icon.resize((128, 128), Image.NEAREST), (x, y))
        sheet.alpha_composite(icon, (x + 130, y + 90))
        body = [*art.BODY, *art.build_entry_names(key, art.CHARS)]
        for i, row in enumerate((2, 3)):
            pose = art.compose(body, "walk", row, 0).crop((12, 8, 52, 60))
            sheet.alpha_composite(pose.resize((80, 104), Image.NEAREST), (x + 165 + i * 82, y))
        d.text((x + 4, y + 130), "%d %s" % (rank, name), fill="white")
    sheet.save(Path(folder) / "rank_gear.png")


def main():
    build_data()
    if "--data" in sys.argv:
        return
    layers = {}
    for pieces in G.values():
        for key, *_, base, colors, metal, mark in pieces:
            entry = build_art(key, base, colors, metal, mark)
            if entry:
                layers[key] = entry
    APPEARANCE.parent.mkdir(exist_ok=True)
    APPEARANCE.write_text(json.dumps(dict(items=layers), ensure_ascii=False, indent="\t") + "\n", encoding="utf8", newline="\n")
    if "--preview" in sys.argv:
        preview(sys.argv[sys.argv.index("--preview") + 1])


if __name__ == "__main__":
    main()
