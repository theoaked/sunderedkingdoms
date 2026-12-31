"""Habilidades de área e zonas persistentes: duas ativas novas por árvore.

Lido por build_area_art.py, que usa os ids e os temas daqui para desenhar os
ícones e o atlas. Os números e textos são os da criação: o que o jogo usa está
em data/spells/area_skills.json e em tools/src_wheel/, e é lá que se muda. Não
chame `write`, que regravaria os valores antigos por cima.

Cada árvore recebe:
 - uma área instantânea (`burst`, scripts/abilities/area_burst.gd) na 2ª
   camada, com uma passiva de raio e a de recarga;
 - uma zona que permanece no chão (`zone`, scripts/abilities/ground_zone.gd)
   na 3ª camada, com passivas de raio, duração, força/ritmo e recarga.
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SPELLS = {}
# árvore -> [(id, camada, nível mínimo, passivas)]
NODES = {}
SKILL = dict(zip(
    "warrior knight paladin barbarian monk archer thief assassin mage battlemage sorcerer necromancer warlock druid shaman healer".split(),
    "blades defense holy heavy unarmed archery stealth stealth elemental elemental elemental shadow shadow nature nature holy".split()))
TRACK = dict(archer="ranged", **{t: "melee" for t in "warrior knight barbarian monk thief assassin".split()})

STEEL, IRON, GOLD = [.82, .9, 1], [.55, .72, .96], [1, .84, .37]
EARTH, KI, FIRE = [.9, .66, .36], [1, .74, .4], [1, .46, .14]
VENOM, NIGHT, ARCANE = [.55, .92, .3], [.62, .4, .95], [.62, .6, 1]
STORM, BONE, HELL = [.7, .84, 1], [.7, .98, .8], [.86, .28, .62]
THORN, WIND, LIGHT = [.5, .86, .36], [.66, .95, .86], [1, .92, .6]


def _base(tree, sid, name, desc, cost, cd, damage, theme, color, script, opts):
    skill = SKILL[tree]
    track = TRACK.get(tree, "magic")
    data = dict(name=name, description=desc, type="ability", skill=skill, skill_track=track,
                resource="mana" if track == "magic" else "stamina", cost=cost, cooldown=cd,
                script="res://scripts/abilities/%s.gd" % script, damage=damage, theme=theme, color=color)
    data.update(opts)
    SPELLS[sid] = data


def burst(tree, sid, name, desc, cost, cd, damage, theme, color, shape, radius, gift, **opts):
    """`gift` = (nome da passiva de raio, efeito extra dela)."""
    _base(tree, sid, name, desc, cost, cd, damage, theme, color, "area_burst",
          dict(shape=shape, radius=radius, **opts))
    leaves = [("gift", gift[0], dict(area_radius_pct=.05, **gift[1]))]
    NODES.setdefault(tree, []).append((sid, 1, 5, leaves))


def zone(tree, sid, name, desc, cost, cd, damage, theme, color, radius, duration, every, names, extra, **opts):
    """`names` = nomes das passivas de raio, duração e força; `extra` = efeitos da última."""
    opts.setdefault("gear_scale", .28)
    _base(tree, sid, name, desc, cost, cd, damage, theme, color, "ground_zone",
          dict(zone=True, radius=radius, duration=duration, every=every, **opts))
    leaves = [("reach", names[0], dict(area_radius_pct=.04)),
              ("linger", names[1], dict(zone_duration_pct=.1)),
              ("gift", names[2], extra)]
    NODES.setdefault(tree, []).append((sid, 2, 9, leaves))


# --- Físicas -----------------------------------------------------------------
burst("warrior", "steel_gale", "Vendaval de Aço",
      "Uma cutilada larga varre um leque à frente e faz sangrar por 4 s.",
      26, 8, 17, "blades", STEEL, "cone", 112, ("Braço Longo", dict(melee_damage_pct=.01)),
      angle=120, bleed=dict(dps=3, duration=4), gear_scale=.8)
zone("warrior", "blade_circle", "Ciranda de Lâminas",
     "Espadas giram ao seu redor por 6 s e acompanham seus passos. Cortam quem chegar perto e fazem sangrar por 3 s.",
     36, 15, 4, "blades", STEEL, 72, 6, .6,
     ("Lâminas Soltas", "Giro Eterno", "Gume Vivo"), dict(zone_power_pct=.06, crit_chance=.005), follow=True,
     dot=dict(element="blood", dps=1, duration=3))
burst("knight", "iron_march", "Marcha de Ferro",
      "Uma onda de choque avança em linha reta. Soma 70% da defesa ao dano e atordoa por 1 s.",
      26, 9, 20, "shields", IRON, "line", 176, ("Passo Pesado", dict(defense=1)),
      width=56, defense_scale=.7, stun=1)
zone("knight", "bulwark_field", "Campo de Escudos",
     "Finca escudos ao redor por 8 s. Inimigos dentro ficam 40% mais lentos; você sofre 12% menos dano enquanto pisar no campo.",
     34, 18, 6, "shields", IRON, 88, 8, .8,
     ("Linha Ampla", "Vigília", "Muro Cerrado"), dict(zone_power_pct=.05, max_hp=5),
     defense_scale=.15, slow=.6, guard=dict(damage_reduction_pct=.12))
burst("paladin", "dawn_hammers", "Martelos da Alvorada",
      "Cinco martelos de luz caem na área mirada. Cada impacto causa 50% mais dano a mortos-vivos.",
      32, 9, 15, "sunbeams", GOLD, "scatter", 88, ("Céu Aberto", dict(heal_power=.02)),
      at_aim=True, range=210, hit_radius=42, count=5, interval=.14, gear_scale=.5,
      bonus_vs_tag=dict(mob_ids="@undead", mult=1.5))
zone("paladin", "solar_pillar", "Pilar Solar",
     "Um pilar estreito de luz queima a área mirada por 6 s e cura aliados dentro dele. No fim ele explode, com duas vezes e meia o dano de um pulso.",
     42, 17, 8, "sunbeams", GOLD, 56, 6, .8,
     ("Meio-dia", "Sol Parado", "Luz Severa"), dict(zone_power_pct=.06, mana_regen=.15),
     at_aim=True, range=204, heal=3, element="holy", light=True, finale=dict(kind="blast", mult=2.5))
burst("barbarian", "earth_rift", "Fenda da Fúria",
      "O machado racha o chão em uma linha à frente. Os atingidos ficam 50% mais lentos por 3 s.",
      30, 8, 28, "rocks", EARTH, "line", 184, ("Rachadura", dict(melee_damage_pct=.01)),
      width=52, slow=dict(factor=.5, duration=3))
zone("barbarian", "raging_ground", "Chão em Fúria",
     "O solo ao redor treme por 6 s, fere e reduz a velocidade dos inimigos em 35%.",
     38, 16, 11, "rocks", EARTH, 90, 6, .9,
     ("Epicentro", "Réplicas", "Pedra Bruta"), dict(zone_power_pct=.06, max_stamina=3), slow=.65, gear_scale=.35)
burst("monk", "ki_wave", "Onda de Ki",
      "Duas ondas partem do monge em todas as direções. Cada uma causa 75% do dano do Soco.",
      26, 8, 0, "petals", KI, "circle", 92, ("Sopro Longo", dict(punch_damage_pct=.015)),
      waves=2, interval=.3, mult=.75, punch_base=True)
zone("monk", "fist_mandala", "Mandala dos Punhos",
     "Desenha uma mandala por 7 s. Punhos de ki golpeiam os inimigos dentro dela e você recupera 2 de stamina por pulso.",
     34, 16, 0, "petals", KI, 80, 7, .7,
     ("Círculo Interior", "Respiração", "Mil Palmas"), dict(zone_rate_pct=.05, punch_speed_pct=.01),
     mult=.3, punch_base=True, restore=dict(stamina=2))
burst("archer", "splinter_arrow", "Flecha Estilhaçante",
      "A flecha explode no ponto mirado e espalha farpas que sangram por 4 s.",
      26, 7, 24, "arrows", FIRE, "circle", 66, ("Farpas Largas", dict(ranged_damage_pct=.01)),
      at_aim=True, range=270, delay=.22, bleed=dict(dps=3, duration=4), requires_weapon=["bow"], gear_scale=.8)
zone("archer", "burning_field", "Campo Incendiado",
     "Flechas em chamas cobrem a área mirada. O fogo permanece por 6 s e queima quem entrar.",
     36, 16, 6, "arrows", FIRE, 74, 6, .6,
     ("Dispersão", "Óleo Espesso", "Pontas Rubras"), dict(zone_power_pct=.06, crit_chance=.005),
     at_aim=True, range=250, element="fire", dot=dict(element="fire", dps=2, duration=2),
     requires_weapon=["bow"], light=True)
burst("thief", "shrapnel_bomb", "Bomba de Estilhaços",
      "Arremessa uma bomba que explode na mira e atordoa por 0,8 s.",
      25, 8, 23, "smoke", VENOM, "circle", 62, ("Carga Extra", dict(trap_power_pct=.03)),
      at_aim=True, range=184, delay=.3, stun=.8)
zone("thief", "toxic_cloud", "Nuvem Tóxica",
     "Quebra um frasco na mira. A nuvem dura 7 s, envenena e reduz a velocidade em 30%. Fogo a explode.",
     32, 15, 5, "smoke", VENOM, 78, 7, .7,
     ("Frasco Cheio", "Ar Parado", "Dose Forte"), dict(zone_power_pct=.06, trap_power_pct=.02),
     at_aim=True, range=184, element="poison", dot=dict(element="poison", dps=3, duration=3), slow=.7, flammable=True)
burst("assassin", "dagger_fan", "Leque de Adagas",
      "Lança adagas em todas as direções. Causa 60% a mais em emboscadas ou contra vítimas lentas.",
      27, 8, 20, "shadows", NIGHT, "circle", 94, ("Adagas Longas", dict(backstab_pct=.03)),
      backstab_mult=1.6, gear_scale=.8)
zone("assassin", "midnight_veil", "Véu da Meia-Noite",
     "Cobre a área mirada de sombras por 6 s. Fere, reduz a velocidade em 40% e abre a guarda para golpes pelas costas.",
     34, 16, 7, "shadows", NIGHT, 76, 6, .65,
     ("Sombra Larga", "Noite Longa", "Fio Oculto"), dict(zone_rate_pct=.05, backstab_pct=.02),
     at_aim=True, range=190, element="shadow", slow=.6)

# --- Mágicas -----------------------------------------------------------------
burst("mage", "flame_wave", "Onda Flamejante",
      "Um leque de fogo avança à frente e deixa os inimigos queimando por 3 s.",
      32, 6, 32, "flames", FIRE, "cone", 124, ("Maré de Fogo", dict(magic_damage_pct=.01)),
      angle=80, dot=dict(element="fire", dps=4, duration=3), gear_scale=.9)
zone("mage", "sea_of_flames", "Mar de Chamas",
     "Incendeia a área mirada por 7 s. O fogo nasce pequeno e se espalha até quase o dobro do raio. Quem pisa nele continua queimando por 2 s.",
     44, 15, 8, "flames", FIRE, 84, 7, .6,
     ("Fogo Alastrado", "Combustão Lenta", "Calor Branco"), dict(zone_power_pct=.06, max_mana=3),
     at_aim=True, range=220, element="fire", dot=dict(element="fire", dps=3, duration=2), light=True,
     spread=[.7, 1.35])
burst("battlemage", "arcane_burst", "Detonação Arcana",
      "Energia explode ao redor do conjurador. Soma 40% da defesa ao dano.",
      29, 6, 36, "runes", ARCANE, "circle", 88, ("Eco da Runa", dict(max_mana=3)),
      defense_scale=.4, gear_scale=.9)
zone("battlemage", "rune_orbit", "Órbita Rúnica",
     "Runas giram ao seu redor por 7 s, seguem seus passos e ferem inimigos próximos. No fim, oito delas disparam para todos os lados.",
     40, 16, 7, "runes", ARCANE, 76, 7, .6,
     ("Órbita Larga", "Runas Perenes", "Inscrição Funda"), dict(zone_power_pct=.05, enchant_power_pct=.02),
     follow=True, light=True, finale=dict(kind="shards", count=8, mult=1.5, range=190))
burst("sorcerer", "star_shards", "Chuva de Estrelas",
      "Sete fragmentos caem na área mirada. Cada um explode em um pequeno raio.",
      38, 8, 30, "sparks", STORM, "scatter", 104, ("Céu Partido", dict(crit_chance=.006)),
      at_aim=True, range=230, hit_radius=46, count=7, interval=.11, gear_scale=.7)
zone("sorcerer", "static_storm", "Tempestade Estática",
     "Uma tempestade permanece na mira por 8 s. A cada pulso, raios atingem até três inimigos.",
     46, 17, 13, "sparks", STORM, 108, 8, .8,
     ("Frente Fria", "Céu Fechado", "Alta Tensão"), dict(zone_rate_pct=.06, crit_chance=.004),
     at_aim=True, range=230, element="lightning", targets=3, gear_scale=.4, light=True)
burst("necromancer", "bone_wave", "Maré de Ossos",
      "Ossos irrompem em duas ondas ao redor. Os atingidos ficam 40% mais lentos por 2 s, e a segunda onda faz sangrar por 4 s.",
      32, 8, 14, "hands", BONE, "circle", 96, ("Vala Comum", dict(max_hp=4)),
      waves=2, interval=.34, slow=dict(factor=.6, duration=2), gear_scale=.4,
      bleed=dict(dps=2, duration=4), bleed_last=True)
zone("necromancer", "grasping_graves", "Covas Famintas",
     "Mãos mortas brotam na mira por 8 s, seguram os inimigos (60% mais lentos) e drenam 10% do dano.",
     42, 17, 8, "hands", BONE, 80, 8, .8,
     ("Terra Revolvida", "Sono Inquieto", "Garras Frias"), dict(zone_power_pct=.05, drain_power=.02),
     at_aim=True, range=210, element="shadow", slow=.4, drain=.1)
burst("warlock", "brimstone_rain", "Chuva de Enxofre",
      "Cinco brasas profanas caem na área mirada e queimam por 3 s.",
      34, 9, 16, "corruption", HELL, "scatter", 90, ("Céu Rubro", dict(curse_power=.02)),
      at_aim=True, range=220, hit_radius=44, count=5, interval=.15,
      dot=dict(element="fire", dps=3, duration=3), gear_scale=.45)
zone("warlock", "corruption_pool", "Poça de Corrupção",
     "Uma poça se espalha na mira por 8 s. O dano cresce 10% a cada pulso.",
     42, 18, 4, "corruption", HELL, 82, 8, .7,
     ("Mancha Viva", "Praga Lenta", "Bile Negra"), dict(zone_power_pct=.05, curse_power=.02),
     at_aim=True, range=210, element="shadow", ramp=.1, gear_scale=.22)
burst("druid", "thorn_eruption", "Erupção de Espinhos",
      "Espinhos rompem o solo ao redor do druida. Fazem sangrar e envenenam por 4 s.",
      28, 8, 21, "brambles", THORN, "circle", 90, ("Raízes Fundas", dict(hp_regen=.1)),
      bleed=dict(dps=4, duration=4), poison=dict(dps=2, duration=4), gear_scale=.55)
zone("druid", "bramble_grove", "Bosque de Espinheiros",
     "Um espinheiro cresce na mira por 9 s. Fere, reduz a velocidade em 45% e cura aliados dentro dele.",
     44, 18, 6, "brambles", THORN, 88, 9, .9,
     ("Mata Cerrada", "Estação Longa", "Espinho Velho"), dict(zone_power_pct=.05, heal_power=.02),
     at_aim=True, range=210, heal=3, slow=.55)
burst("shaman", "thunder_stomp", "Pisada do Trovão",
      "O chão ressoa ao redor do xamã. Fere e atordoa por 0,9 s.",
      30, 9, 21, "rocks", STORM, "circle", 86, ("Eco do Trovão", dict(max_mana=3)),
      stun=.9, gear_scale=.55, element="lightning")
zone("shaman", "ancestral_tornado", "Tornado Ancestral",
     "Um tornado nasce na mira e persegue inimigos por 7 s, ferindo tudo o que tocar.",
     42, 18, 6, "winds", WIND, 60, 7, .6,
     ("Olho Aberto", "Vento Teimoso", "Rajada Viva"), dict(zone_rate_pct=.05, move_speed_pct=.005),
     at_aim=True, range=210, seek=62, gear_scale=.24)
burst("healer", "radiant_wave", "Onda Radiante",
      "Uma onda de luz fere inimigos e cura todos os aliados ao redor.",
      32, 9, 18, "flowers", LIGHT, "circle", 100, ("Alcance da Graça", dict(heal_power=.02)),
      heal=16, gear_scale=.45, element="holy")
zone("healer", "garden_of_light", "Jardim de Luz",
     "Flores de luz cobrem a área mirada por 9 s. Ferem inimigos e curam aliados a cada pulso.",
     44, 18, 6, "flowers", LIGHT, 86, 9, .9,
     ("Canteiro Largo", "Florada Longa", "Pétala Viva"), dict(zone_power_pct=.05, mana_regen=.15),
     at_aim=True, range=204, heal=5, element="holy", light=True)


def attach(tree_id, tiers, skill, describe, quicken):
    """Acrescenta as ativas novas ao fim das camadas e devolve as passivas prontas."""
    undead = json.loads((ROOT / "data/spells/physical.json").read_text(encoding="utf8"))
    undead = undead["paladin_hammer"]["bonus_vs_tag"]["mob_ids"]
    for sid, layer, level, leaves in NODES[tree_id]:
        sp = SPELLS[sid]
        if sp.get("bonus_vs_tag", {}).get("mob_ids") == "@undead":
            sp["bonus_vs_tag"]["mob_ids"] = undead
        pid = "path_" + sid
        hub = dict(name=sp["name"], type="active", description=sp["description"], spell=sid,
                   skill=skill, max_rank=5, cost=2,
                   rank_scaling=dict(power_pct=.09, cooldown_pct=-.03), min_level=level)
        nodes = []
        for suffix, title, effects in leaves:
            nodes.append((pid + "_" + suffix, dict(
                name=title, type="passive", skill=skill, effects=effects, max_rank=3, cost=1,
                description=describe("Vale para todas as suas habilidades em área."
                                     if suffix in ("gift", "reach") and "area_radius_pct" in effects
                                     else "Vale para todos os seus efeitos que ficam no chão.", effects, 3))))
        # Raio e recarga nas bordas; duração e força logo abaixo.
        nodes.insert(1, quicken(pid, hub))
        tiers[layer].append((pid, hub, nodes))


def write():
    path = ROOT / "data/spells/area_skills.json"
    path.write_text(json.dumps(SPELLS, ensure_ascii=False, indent="\t") + "\n", encoding="utf8")
