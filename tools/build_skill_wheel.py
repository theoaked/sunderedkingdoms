"""Monta a roda de talentos: data/perks/wheel.json (o que o jogo lê) e
docs/analise-mecanicas/arvore-dados.js (o esquema navegável, arvore.html).

A matéria-prima são as 16 árvores de antes da roda, em tools/src_wheel/
(geradas por build_perks_v14.py), e as magias de data/spells.

    python tools/build_skill_wheel.py            grava
    python tools/build_skill_wheel.py --check    só confere

Coordenadas: `turn` é a posição em volta da roda, em classes (0 a 16, 0 no
topo, sentido horário); `r` é a distância do centro.
"""
import glob
import heapq
import json
import math
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DOCS = os.path.join(ROOT, "docs", "analise-mecanicas")


def load(*path):
    with open(os.path.join(ROOT, *path), encoding="utf8") as f:
        return json.load(f)


TREES = {**load("tools", "src_wheel", "physical.json"), **load("tools", "src_wheel", "arcane.json")}
SPELLS = load("data", "spells.json")
for name in glob.glob(os.path.join(ROOT, "data", "spells", "*.json")):
    SPELLS.update(load(name))

# ------------------------------------------------------------------ regras

COST = {"start": 0, "small": 1, "notable": 2, "active": 2, "keystone": 3}
## Pontos gastos na árvore inteira para abrir cada anel.
GATES = {1: 0, 2: 10, 3: 30, 4: 70, 5: 120}
RING_NAMES = {1: "Origens", 2: "Fronteiras", 3: "Caminhos", 4: "Domínios", 5: "Trono Partido"}
SMALL = 1.5     # nó pequeno: 1 ponto vale 1,5 rank de hoje
NOTABLE = 3     # notável e origem: 1,5 rank por ponto, como o pequeno
STEPS = ("trap_max", "multishot_extra", "rain_waves", "whirl_ticks", "summon_limit", "chain_jumps")

# ------------------------------------------------------------------ anel 1: origens
# Ordem em volta da roda: cada classe tem algo em comum com as duas vizinhas.
# (id, nome, ativas, passivas do meio, lado esquerdo, lado direito, notáveis)
CLASSES = [
    ("warrior", "Guerreiro", "warrior_charge warrior_pierce steel_gale",
     "Pedra de Amolar|Mão Firme|Brecha na Guarda", "Exercícios de Esgrima|Fôlego de Aço|Ritmo de Batalha",
     "Couro Curtido|Veterano|Vontade de Ferro", "Mestre das Lâminas|Senhor da Guerra"),
    ("knight", "Cavaleiro", "knight_taunt knight_shield_bash shield_quake",
     "Escudeiro|Placas Pesadas|Contrapeso", "Prática de Escudada|Força do Escudo|Postura de Guarda",
     "Vigilância|Fortitude|Inabalável", "Paragão da Cavalaria|Presença Imponente"),
    ("paladin", "Paladino", "paladin_hammer dawn_edge dawn_hammers",
     "Força Sagrada|Justo|Radiância", "Voto de Proteção|Guardião|Proteção Sagrada",
     "Hino|Imposição das Mãos|Misericórdia", "Templário|Portador da Luz"),
    ("healer", "Curandeiro", "healing_circle star_light renew",
     "Toque Gentil|Pureza|Lança de Luz", "Vigília|Proteção Divina|Santuário",
     "Acólito|Prece|Bênção", "Santo|Farol da Luz"),
    ("shaman", "Xamã", "storm_totem lightning_call thunder_stomp",
     "Ar Carregado|Nuvem de Trovão|Campo Estático", "Transe|Tambores|Seiva",
     "Entalhador de Totens|Ancestrais|Guarda Espiritual", "Senhor do Trovão|Andarilho Espiritual"),
    ("druid", "Druida", "summon_wolf wolf_form thorn_eruption boar_form",
     "Herbalismo|Feroz|Garras", "Coletor|Luar|Rebrota",
     "Chamado da Matilha|Pele de Casca|Crescimento Selvagem", "Alfa|Coração Selvagem"),
    ("necromancer", "Necromante", "raise_skeleton ossuary bone_wave",
     "Pacto Sombrio|Ossuário|Essência Vital", "Mórbido|Laço Espectral|Saber do Lich",
     "Frio da Cova|Preço de Sangue|Tutela Fúnebre", "Senhor dos Ossos|Colheita de Almas"),
    ("warlock", "Bruxo", "weakness_curse slowing_hex pact_hound",
     "Língua Maldita|Malícia|Peso da Maldição", "Sifão|Toque Vital|Armadura de Almas",
     "Sussurros Sombrios|Marca do Pacto|Olhar do Vazio", "Arquidemônio|Devorador de Almas"),
    ("sorcerer", "Feiticeiro", "chain_lightning cinder_split star_shards",
     "Centelha|Estática|Centelhas", "Entropia|Couraça de Estilhaços|Ruína",
     "Mana Selvagem|Sobrecarga|Tempestade de Mana", "Reação em Cadeia|Senhor do Caos"),
    ("mage", "Mago", "fire_bolt ice_lance flame_wave arcane_shield",
     "Brasa|Frio Cortante|Piromania", "Condutor|Foco Elemental|Refração",
     "Estudo das Faíscas|Manto de Brasas|Armadura Elemental", "Arquimago|Mente Astral"),
    ("battlemage", "Mago de Batalha", "arcane_strike runic_forge mana_shield",
     "Empunhadura Rúnica|Lâmina Carregada|Escudo Arcano", "Pele Arcana|Fluxo Arcano|Foco de Batalha",
     "Esgrima Mística|Reflexo Arcano|Vigor da Lâmina", "Cavaleiro Arcano|Metal Vivo"),
    ("assassin", "Assassino", "assassin_backstab assassin_pierce dagger_fan",
     "Estudo do Alvo|Flanco Exposto|Golpe Vital", "Pronto para Matar|Umbral|Letalidade",
     "Silêncio|Lâminas Serrilhadas|Cortes Fundos", "Mão da Morte|Lâmina da Noite"),
    ("thief", "Ladrão", "thief_pickpocket thief_vanish shrapnel_bomb",
     "Dedos Leves|Esperteza de Rua|Passo Fantasma", "Penumbra|Ataque Veloz|Andarilho das Sombras",
     "Gato de Beco|Mestre da Fuga|Truques Sujos", "Mestre Ladrão|Fantasma"),
    ("archer", "Arqueiro", "archer_multishot splinter_arrow archer_arrow_rain burning_field",
     "Força no Arco|Mira Firme|Olho de Águia", "Laço Experiente|Passo Leve|Saber do Caçador",
     "Aljava Ajustada|Passo da Chuva|Patrulheiro", "Olho Mortal|Saraivada"),
    ("monk", "Monge", "monk_flurry still_palm ki_wave",
     "Nós dos Dedos|Mãos Rápidas|Golpe do Tigre", "Postura da Garça|Passos de Trovão|Foco Interior",
     "Meditação|Corpo de Pedra|Respiração", "Grão-Mestre|Iluminação"),
    ("barbarian", "Bárbaro", "barbarian_war_cry barbarian_leap axe_storm",
     "Selvageria|Talho Largo|Carnificina", "Marcas Tribais|Impulso|Endurecido",
     "Embalo|Pião de Aço|Couro Grosso", "Chefe Tribal|Titã"),
]
IDS = [c[0] for c in CLASSES]

## Passivas que reagem a estados (scripts/combat/states.gd): o que cada uma faz
## no lugar do número antigo. Só entra o que a própria classe consegue causar;
## o que ficou de fora guarda o bônus direto que já tinha.
B, C, W, P, D, M, S = ("vs_%s_pct" % s for s in ("burning", "cold", "wet", "poisoned", "bleeding", "marked", "slowed"))
REACTIVE = {
    "warrior": {"Mão Firme": {D: .07}, "Brecha na Guarda": {S: .07}, "Ritmo de Batalha": {"react_stamina_pct": .06}, "Senhor da Guerra": {"melee_damage_pct": .03, "react_power_pct": .2}},
    "knight": {"Contrapeso": {S: .07}, "Inabalável": {"react_barrier_pct": .03}, "Presença Imponente": {"taunt_duration": 3, "taunt_weaken_pct": .12, "react_barrier_pct": .05}},
    "paladin": {"Radiância": {S: .07}},
    "healer": {"Lança de Luz": {S: .07}},
    "shaman": {"Nuvem de Trovão": {W: .07}, "Campo Estático": {"react_power_pct": .1}, "Seiva": {"react_mana_pct": .04}, "Andarilho Espiritual": {W: .08, "react_speed_pct": .15}},
    "druid": {"Feroz": {D: .07}, "Garras": {P: .07}, "Rebrota": {"react_heal_pct": .02}, "Coração Selvagem": {"max_hp": 15, "state_duration_pct": .25}},
    "necromancer": {"Ossuário": {D: .07}, "Essência Vital": {"react_heal_pct": .02}, "Saber do Lich": {D: .07}, "Colheita de Almas": {"magic_damage_pct": .03, "react_mana_pct": .08}},
    "warlock": {"Malícia": {M: .07}, "Peso da Maldição": {"state_duration_pct": .12}, "Olhar do Vazio": {B: .07}, "Devorador de Almas": {M: .08, "react_heal_pct": .03}},
    "sorcerer": {"Centelhas": {W: .07}, "Couraça de Estilhaços": {"react_barrier_pct": .03}, "Ruína": {B: .07}, "Senhor do Caos": {"magic_damage_pct": .03, "react_power_pct": .2}},
    "mage": {"Frio Cortante": {C: .07}, "Piromania": {B: .07}, "Refração": {"react_mana_pct": .04}, "Mente Astral": {"max_mana": 15, "react_power_pct": .2}},
    "battlemage": {"Escudo Arcano": {"react_barrier_pct": .03}, "Foco de Batalha": {B: .07}, "Metal Vivo": {"defense": 2, "react_barrier_pct": .05}},
    "assassin": {"Flanco Exposto": {M: .07}, "Golpe Vital": {D: .07}, "Cortes Fundos": {"state_duration_pct": .12}, "Lâmina da Noite": {M: .08, "react_speed_pct": .15}},
    "thief": {"Esperteza de Rua": {P: .07}, "Passo Fantasma": {"react_speed_pct": .1}, "Truques Sujos": {"state_duration_pct": .12}, "Fantasma": {P: .08, "react_stamina_pct": .1}},
    "archer": {"Mira Firme": {C: .07}, "Olho de Águia": {"far_mark_time": 3, M: .03}, "Patrulheiro": {"react_stamina_pct": .06}, "Saraivada": {"rain_waves": 1, "multishot_extra": 1, B: .08}},
    "monk": {"Mãos Rápidas": {S: .07}, "Respiração": {"react_heal_pct": .02}, "Iluminação": {"react_stamina_pct": .1, "react_speed_pct": .15}},
    "barbarian": {"Talho Largo": {D: .07}, "Carnificina": {S: .07}, "Endurecido": {"react_barrier_pct": .03}, "Titã": {"max_hp": 20, "react_power_pct": .2}},
}

# ------------------------------------------------------------------ anel 2: fronteiras
# A fronteira i fica entre a classe i e a i+1.
# (nome, ativas, (classe, notável), bônus somado, o que as duas têm em comum)
FRONTIERS = [
    ("Linha de Frente", "iron_march warrior_riposte", ("warrior", "Rolo Compressor"), {"counter_pct": .15}, "Segurar o inimigo e devolver o golpe"),
    ("Juramento", "paladin_consecrate bulwark_field", ("knight", "Égide"), {"heal_power": .08}, "Defesa e arma sagrada"),
    ("Altar", "guardian_aura radiant_wave town_portal", ("paladin", "Bastião da Fé"), {"heal_power": .08}, "Luz que cura e protege"),
    ("Fonte", "life_tree garden_of_light", ("shaman", "Dança da Chuva"), {"heal_power": .08}, "Cura que fica no chão"),
    ("Clareira", "root_circle raven_form", ("druid", "Arquidruida"), {"magic_damage_pct": .04}, "Natureza e espíritos"),
    ("Vida e Morte", "bramble_grove summon_spectre", ("necromancer", "Eterno"), {"summon_power": .1}, "Companheiros e o que os alimenta"),
    ("Sepulcro", "life_drain grasping_graves", ("necromancer", "Mestre da Morte"), {"curse_power": .1}, "Sombra que rouba vida"),
    ("Fogo Profano", "brimstone_rain corruption_pool", ("warlock", "Pacto Demoníaco"), {"crit_chance": .02}, "Magia que se espalha e apodrece"),
    ("Tempestade", "prism_shards static_storm", ("mage", "Elementalista Supremo"), {"max_mana": 15}, "Gelo e raio"),
    ("Forja", "rune_orbit sea_of_flames", ("battlemage", "Mago de Guerra"), {"magic_damage_pct": .05}, "Fogo e runas"),
    ("Lâmina Encantada", "spellblade assassin_shadow_blade", ("battlemage", "Liga Arcana"), {"enchant_power_pct": .15}, "Arma encantada"),
    ("Beco", "assassin_shadow_step assassin_hemorrhage", ("assassin", "Marca da Morte"), {"bleed_pct": .15}, "Sumir, reaparecer e sangrar"),
    ("Emboscada", "archer_snare_trap thief_caltrops", ("archer", "Caçador Armadilheiro"), {"stealth_bonus_pct": .1}, "Armadilhas"),
    ("Vento", "monk_thunder_fists archer_frost_arrows", ("monk", "Alma de Diamante"), {"move_speed_pct": .03}, "Leveza, esquiva e armas carregadas"),
    ("Corpo", "raging_ground fist_mandala", ("barbarian", "Ira Ancestral"), {"punch_damage_pct": .06}, "Força do próprio corpo"),
    ("Fúria de Aço", "barbarian_whirl blade_circle", ("barbarian", "Sede de Sangue"), {"melee_damage_pct": .04}, "Giros e aço em volta"),
]
## Passivas que nascem de uma técnica: {fronteira: [(nome, texto, de onde vem)]}.
CONVERTED = {13: [
    ("Cambalhota", "A sua esquiva rola 1 passo a mais.", "archer_roll", {"dodge_tiles": 1}),
    ("Passo do Vento", "Por 1,5 s depois de esquivar: 30% mais velocidade e 25% menos dano recebido.", "monk_wind_step",
     {"after_dodge_speed_pct": .3, "after_dodge_guard_pct": .25}),
]}

## Talentos que mudam uma técnica, colados nela: {técnica: (classe, nome, texto,
## efeitos, desvio em voltas, raio)}. Só se chega a eles por ela.
TWISTS = {
    "fire_bolt": ("mage", "Rastro de Brasas", "A Seta de Fogo deixa chamas no chão onde termina, por 3 s. Elas queimam os inimigos que pisarem, não ferem você e não pegam na água.",
                  {"fire_bolt_ground_pct": .1}, .16, 893),
    "ice_lance": ("mage", "Geada Rasteira", "A Lança de Gelo deixa gelo no chão onde termina. Inimigos em cima dele ficam gelados e mais lentos. Fogo o derrete em poça, e raio na poça dá choque em quem estiver nela.",
                  {"ice_lance_ground": 4}, -.5, 838),
}

# ------------------------------------------------------------------ anel 3: caminhos
# O caminho k fica na direção da classe 2k e liga as duas fronteiras dela.
PATHS = [
    ("Caminho do Aço", "barbarian_dash warrior_execution earth_rift",
     [("Instinto Assassino", {"crit_chance": .024, "melee_damage_pct": .03}), ("Postura Firme", {"counter_pct": .15, "defense": 4})]),
    ("Caminho da Fé", "solar_pillar knight_shield_wall",
     [("Coro", {"aura_power_pct": .12, "mana_regen": 1}), ("Último Bastião", {"damage_reduction_pct": .024, "hp_regen": 2})]),
    ("Caminho dos Espíritos", "spider_form ancestral_tornado spirit_crows bear_form frost_slime_form",
     [("Laço Totêmico", {"summon_limit": 1, "chain_jumps": 1}), ("Coração de Carvalho", {"max_hp": 24, "form_duration_pct": .09})]),
    ("Caminho do Além", "jackal_form summon_bear red_tithe scorpion_form treant_form",
     [("Exército Imortal", {"summon_duration_pct": .18, "summon_defense": 3}), ("Além do Véu", {"drain_power": .12, "magic_damage_pct": .03})]),
    ("Caminho do Caos", "astral_well shadow_form",
     [("Pacto de Sangue", {"magic_damage_pct": .09, "max_hp": -15}), ("Redemoinho do Caos", {"chain_jumps": 1, "death_explosion": .09})]),
    ("Caminho Arcano", "warrior_flame_blade spectral_blades forge_guard",
     [("Eco Arcano", {"cost_reduction_pct": .03, "mana_regen": 1}), ("Têmpera Arcana", {"enchant_power_pct": .15, "enchant_duration": 6})]),
    ("Caminho da Caça", "midnight_veil toxic_cloud thief_poison_blade snow_hunter",
     [("Tocaia", {"stealth_bonus_pct": .24, "backstab_pct": .12}), ("Saber dos Venenos", {"trap_power_pct": .12, "enchant_power_pct": .09})]),
    ("Caminho do Corpo", "lotus_kick rupture_ground",
     [("Água que Flui", {"punch_speed_pct": .06, "move_speed_pct": .024}), ("Laceração", {"bleed_chance": .048, "bleed_pct": .18})]),
]

# ------------------------------------------------------------------ anel 4: domínios
# O domínio d junta os caminhos 2d e 2d+1. A pedra-chave muda uma regra e cobra por isso.
DOMAINS = [
    ("Baluarte", "paladin_divine_shield gargoyle_form",
     [("Muralha Viva", {"damage_reduction_pct": .036, "defense": 6}), ("Juramento Eterno", {"heal_power": .09, "max_hp": 30})],
     ("Juramento de Ferro", "Metade da sua defesa soma ao dano de todo golpe direto.", "Você anda 15% mais devagar.")),
    ("Ciclo", "wraith_form grave_archon elder_root_form",
     [("Líder da Matilha", {"summon_power": .15, "summon_limit": 1}), ("Sangue Antigo", {"form_duration_pct": .15, "damage_reduction_pct": .024})],
     ("Voz da Legião", "O limite de invocações sobe de 4 para 6.", "Seu próprio dano cai 30%.")),
    ("Arcano", "fire_form meteor cataclysm",
     [("Mente Una", {"cost_reduction_pct": .048, "max_mana": 24}), ("Calor Branco", {"magic_damage_pct": .072, "zone_power_pct": .09})],
     ("Mente sobre Carne", "40% do dano recebido sai da mana.", "Toda cura em você vale metade.")),
    ("Instinto", "barbarian_blood_rage blood_moon hellhound_form",
     [("Punho do Dragão", {"crit_chance": .036, "melee_damage_pct": .06}), ("Pés de Vento", {"dodge_chance": .03, "stamina_regen": 2})],
     ("Reflexo Perfeito", "O golpe depois da esquiva perfeita dá 100% a mais de dano, em vez de 50%.", "A esquiva comum gasta o dobro de vigor.")),
]

# ------------------------------------------------------------------ anel 5: centro
CENTER = [
    ("active", "wyrm_form"),
    ("keystone", "Técnica Pura", "Habilidades causam 25% mais dano.", "O ataque básico causa 40% menos."),
    ("keystone", "Sexto Sentido", "A barra ganha um sexto espaço.", "Todas as recargas ficam 15% maiores."),
    ("keystone", "Elementos em Choque", "Lançar um elemento diferente do último causa 30% mais dano.", "Repetir o mesmo elemento causa 15% menos."),
    ("active", "mimic"),
    ("keystone", "Sangue por Poder", "Sem mana ou vigor, a habilidade gasta vida e sai mesmo assim.", "A vida máxima cai 15%."),
    ("keystone", "Segunda Origem", "Abre uma segunda origem, e você cresce a partir dela também.", "Custa 5 pontos e só pode ser feita uma vez."),
    ("keystone", "Ressurreição", "Ao cair, você volta com 40% da vida, uma vez a cada 5 minutos.", "As curas em combate valem 20% menos."),
]

## O que cada pedra-chave soma no Stats (vantagem e preço juntos).
KEYS = {
    "Juramento de Ferro": ("key_oath", {"defense_to_damage": .5, "move_speed_pct": -.15}),
    "Voz da Legião": ("key_legion", {"ally_cap": 2, "all_damage_pct": -.3}),
    "Mente sobre Carne": ("key_mind", {"mana_shield_pct": .4, "healing_received_pct": -.5}),
    "Reflexo Perfeito": ("key_reflex", {"perfect_dodge_pct": .5, "dodge_cost_pct": 1}),
    "Técnica Pura": ("key_technique", {"skill_power_pct": .25, "basic_damage_pct": -.4}),
    "Sexto Sentido": ("key_sixth", {"bar_slots": 1, "cooldown_reduction_pct": -.15}),
    "Elementos em Choque": ("key_elements", {"element_shift_pct": .3, "element_repeat_pct": -.15}),
    "Sangue por Poder": ("key_blood", {"blood_cost": 1, "max_hp_pct": -.15}),
    "Segunda Origem": ("key_origin", {"second_origin": 1}),
    "Ressurreição": ("key_rebirth", {"self_resurrect": 1, "resurrect_hp_pct": .05, "combat_healing_pct": -.2}),
}

# ------------------------------------------------------------------ técnicas unidas
# técnica que some -> (técnica que fica, o que a que fica ganha, por quê)
MERGED = {
    "knight_dash": ("barbarian_dash", "20% menos dano por 2 s depois da arrancada, no rank 3", "Mesma arrancada, com 1 passo de diferença"),
    "thief_dash": ("barbarian_dash", "Vai a 5 passos e não quebra a invisibilidade, no rank 5", "Mesma arrancada, com 1 passo de diferença"),
    "steel_orbit": ("barbarian_whirl", "Recupera 8% do dano causado, no rank 3", "Dois giros em volta, com o mesmo peso de arma"),
    "monk_counter_palm": ("warrior_riposte", "Atordoa por 0,8 s quem for revidado, no rank 3", "Duas posturas que devolvem o golpe recebido"),
    "iron_verdict": ("knight_shield_bash", "Soma 120% da defesa e atordoa por 1,8 s, no rank 5", "Dois golpes frontais que somam a defesa e atordoam"),
    "paladin_devotion_aura": ("guardian_aura", "Vale para o grupo até 5 passos", "Duas auras de defesa e vida por segundo"),
    "oasis": ("garden_of_light", "A cura por pulso sobe para 9 no rank 3 e 13 no rank 5", "Dois círculos de cura no ponto mirado"),
    "sanctum": ("radiant_wave", "Repete em mais 2 pulsos com metade da força, no rank 3", "Duas áreas de luz em volta que ferem e curam"),
    "split_edge": ("assassin_hemorrhage", "O corte inicial passa de 12 para 18", "Dois cortes frontais que abrem sangramento"),
    "gloom_fangs": ("assassin_backstab", "Envenena por 4 s em emboscadas, no rank 3", "Dois golpes frontais com bônus de emboscada"),
    "pilfer_blade": ("thief_pickpocket", "Cura 20% do dano, no rank 3", "Dois golpes frontais que roubam ouro"),
    "venom_fan": ("toxic_cloud", "O primeiro pulso causa o triplo do dano, no rank 3", "Dois venenos em área no ponto mirado"),
    "winter_fan": ("archer_multishot", "Com Flechas Congelantes ativas, o leque retarda em 65%", "Dois leques de flechas"),
    "ember_seal": ("sea_of_flames", "Cada pulso causa 6% mais dano que o anterior, no rank 5", "Dois círculos de fogo no ponto mirado"),
    "arcane_burst": ("runic_forge", "O primeiro pulso causa o dobro do dano, no rank 3", "Duas áreas em volta que somam 40% da defesa"),
    "mana_theft": ("life_drain", "Também devolve 25% do dano em mana", "O mesmo raio, um rouba vida e o outro mana"),
    "bone_guard": ("raise_skeleton", "Ergue dois guerreiros por vez, no rank 5", "Duas invocações de esqueletos corpo a corpo"),
}
## O que muda na magia que fica, por rank: {magia: {rank: trecho da magia}}.
## Entra depois da escala do rank, então o número é o que o texto promete. O
## que vale desde o rank 1 está na própria magia (data/spells).
GAINS = {
    "barbarian_dash": {3: {"self_buff": {"damage_reduction_pct": .2}, "buff_duration": 2.0}, 5: {"tiles": 5, "keeps_stealth": True}},
    "barbarian_whirl": {3: {"heal_pct": .08}},
    "warrior_riposte": {3: {"stun": .8}},
    "knight_shield_bash": {5: {"defense_scale": 1.2, "stun": 1.8}},
    "garden_of_light": {3: {"heal": 9}, 5: {"heal": 13}},
    "radiant_wave": {3: {"waves": 3, "echo": .5}},
    "assassin_backstab": {3: {"ambush_poison": {"dps": 3, "duration": 4}}},
    "thief_pickpocket": {3: {"heal_pct": .2}},
    "toxic_cloud": {3: {"opening": 3.0}},
    "sea_of_flames": {5: {"ramp": .06}},
    "runic_forge": {3: {"opening": 2.0}},
    "raise_skeleton": {5: {"summon": {"count": 2, "limit": 2}}},
}
## Elemento das magias elementais que não o trazem nos dados (o resto sai da
## própria magia ou da skill). Vale para a pedra-chave Elementos em Choque.
ELEMENTS = {"fire": "fire_bolt flame_wave meteor fire_form cinder_split cataclysm forge_guard sea_of_flames warrior_flame_blade brimstone_rain",
            "ice": "prism_shards ice_lance frost_slime_form archer_frost_arrows",
            "lightning": "chain_lightning storm_totem lightning_call static_storm monk_thunder_fists"}
ELEMENT_OF = {s: el for el, ids in ELEMENTS.items() for s in ids.split()}

CHANGED = {"archer_frost_arrows": "Deixa de exigir arco: vale para qualquer arma, como os outros encantamentos.",
           "chain_lightning": "Continua podendo ficar sem recarga: rank 5 e os talentos Centelha, Estática, Mana Selvagem e Reação em Cadeia."}

# ------------------------------------------------------------------ rotas prontas
ROUTES = [
    ("Guerreiro que contra-ataca", "warrior", 30, ["warrior_pierce", "Mestre das Lâminas", "warrior_riposte", "Rolo Compressor", "warrior_execution"]),
    ("Mago que queima tudo", "mage", 60, ["fire_bolt", "flame_wave", "sea_of_flames", "Mago de Guerra", "warrior_flame_blade", "Eco Arcano", "meteor", "Calor Branco"]),
    ("Feiticeiro da corrente sem recarga", "sorcerer", 20, ["chain_lightning", "Centelha", "Estática", "Mana Selvagem", "Reação em Cadeia"]),
    ("Paladino que cura", "paladin", 40, ["paladin_hammer", "guardian_aura", "Bastião da Fé", "garden_of_light", "solar_pillar", "Último Bastião"]),
    ("Necromante com feras", "necromancer", 70, ["raise_skeleton", "Senhor dos Ossos", "summon_spectre", "summon_bear", "Exército Imortal", "grave_archon", "Líder da Matilha", "Voz da Legião"]),
    ("Assassino das sombras", "assassin", 45, ["assassin_pierce", "assassin_backstab", "assassin_shadow_step", "Marca da Morte", "midnight_veil", "Tocaia", "thief_poison_blade"]),
    ("Arqueiro armadilheiro", "archer", 30, ["archer_multishot", "archer_arrow_rain", "archer_snare_trap", "Caçador Armadilheiro", "snow_hunter"]),
    ("Monge do vento", "monk", 40, ["monk_flurry", "Passo do Vento", "Cambalhota", "monk_thunder_fists", "lotus_kick", "Água que Flui"]),
    ("Bárbaro até o centro", "barbarian", 80, ["barbarian_whirl", "Sede de Sangue", "earth_rift", "Instinto Assassino", "barbarian_blood_rage", "Punho do Dragão", "Reflexo Perfeito", "Técnica Pura"]),
]

# ------------------------------------------------------------------ montagem

ICON_IDS = json.load(open(os.path.join(DOCS, "arvore-icones.json"), encoding="utf8"))
source = open(os.path.join(ROOT, "scenes", "ui", "perk_tree.gd"), encoding="utf8").read()
source = source[source.index("const EFFECT_ICONS"):]
EFFECT_ICONS = dict(re.findall(r'"(\w+)": "((?:item|spell):\w+)"', source[:source.index("\n}")]))
source = open(os.path.join(ROOT, "scripts", "globals", "perk_system.gd"), encoding="utf8").read()
LABELS = dict(re.findall(r'^\t"(\w+)": "([^"]+)"', source[source.index("EFFECT_LABELS :="):source.index("PERCENT_KEYS :=")], re.M))
PERCENT = set(re.findall(r'"(\w+)"', source[source.index("PERCENT_KEYS :="):source.index("NEGATIVE_KEYS :=")]))
NEGATIVE = {"cost_reduction_pct", "damage_reduction_pct", "resurrect_cd_pct", "cooldown_reduction_pct"}
LABELS.update({"skill_power_pct": "dano e cura das habilidades", "max_hp": "vida máxima", "max_stamina": "vigor máximo",
               "hp_regen": "vida por segundo", "stamina_regen": "vigor por segundo", "mana_regen": "mana por segundo",
               "kill_heal": "vida por inimigo morto", "self_resurrect": "ressurreição própria", "portal_return": "Uma saída fica aberta por 60 s no ponto de partida do Portal"})
EFFECT_ICONS.setdefault("skill_power_pct", "spell:magic_bolt")

nodes, edges, problems = {}, [], []
where = {}       # técnica atual -> nó novo
used = set()     # (classe, passiva) já colocada
chain = {}       # passiva -> quanto ela encurta a Corrente de Raios


def number(v):
    return ("%.1f" % v).rstrip("0").rstrip(".").replace(".", ",")


def describe(effects):
    parts = []
    for key, v in effects.items():
        if key == "portal_return":
            parts.append(LABELS[key])
        elif key.endswith("_pct") or key in PERCENT:
            parts.append("%s%s%% %s" % ("-" if key in NEGATIVE or v < 0 else "+", number(abs(v) * 100), LABELS[key]))
        else:
            parts.append("%s%s %s" % ("-" if v < 0 else "+", number(abs(v)), LABELS[key]))
    return "; ".join(parts)


def passive(tree, name, kind):
    """Efeitos da passiva atual, na escala do nó novo."""
    found = [(k, n) for k, n in TREES[tree]["nodes"].items() if n["name"] == name and n["type"] == "passive"]
    if not found:
        problems.append("passiva não existe: %s / %s" % (tree, name))
        return {}
    if (tree, name) in used:
        problems.append("passiva repetida: %s / %s" % (tree, name))
    used.add((tree, name))
    out = {}
    for key, v in found[0][1]["effects"].items():
        if key == "technique_cooldown_pct":
            # As quatro da Corrente de Raios, no valor cheio de antes.
            chain[name] = round(v * found[0][1]["max_rank"], 4)
            continue
        times = NOTABLE if kind in ("notable", "start") else SMALL
        out[key] = max(1, int(v * times)) if key in STEPS else round(v * times, 4)
        if not key.endswith("_pct") and key not in PERCENT and key not in STEPS and abs(out[key]) >= 3:
            out[key] = round(out[key])
    return out


def spot(turn, r):
    a = math.radians(turn * 22.5 - 90)
    return round(math.cos(a) * r, 1), round(math.sin(a) * r, 1)


def add(nid, kind, turn, r, ring, name, area, **extra):
    if nid in nodes:
        problems.append("nó repetido: " + nid)
    x, y = spot(turn, r)
    nodes[nid] = {"id": nid, "k": kind, "x": x, "y": y,
                  "t": round(turn % 16, 3), "g": ring, "n": name, "a": area, "c": COST[kind], **extra}
    return nid


def add_passive(nid, kind, turn, r, ring, tree, name, area, plus=None):
    effects = passive(tree, name, kind)
    effects = dict(REACTIVE.get(tree, {}).get(name, effects))
    for key, v in (plus or {}).items():
        effects[key] = round(effects.get(key, 0) + v, 4)
    return add(nid, kind, turn, r, ring, name, area, e=effects, o=[tree])


def add_active(spell, turn, r, ring, area):
    tree, old = next((t, n) for t, d in TREES.items() for n in d["nodes"].values() if n.get("spell") == spell)
    text = re.split(r" Cada rank acima| Maximize as quatro", old["description"])[0]
    text = text.replace(" Escala com", "\nEscala com").split("\n")[0].strip()
    joined = [k for k, m in MERGED.items() if m[0] == spell]
    spec = SPELLS[spell]
    extra = {"s": spell, "d": text, "o": [tree] + [owner(j) for j in joined if owner(j) != tree],
             "m": [[title(j), MERGED[j][1]] for j in joined],
             "f": "%s %s · recarga %s s" % (number(spec.get("cost", 0)), "de vigor" if spec.get("resource") == "stamina" else "de mana", number(spec.get("cooldown", 0)))}
    script = str(spec.get("script", ""))
    extra["cat"] = ("Encantamento de arma" if "weapon_enchant" in script or spell == "spellblade"
                    else "Invocação" if "summon" in script or "summon" in spec
                    else "Transformação" if spell.endswith("_form") or spell == "mimic"
                    else "Efeito no chão" if spec.get("zone") or "sigil" in script or "traps" in script or spec.get("type") in ("snare", "caltrops")
                    else "Movimento" if "evade" in script or "movement" in script
                    else "Proteção e apoio" if spell == "thief_vanish" or spell.endswith(("_curse", "_hex")) or spec.get("type") == "buff" or any(k in script for k in ("heal", "shout", "counter", "portal")) or spec.get("buff") or spec.get("self_buff")
                    else "Ataque")
    if spell in CHANGED:
        extra["ch"] = CHANGED[spell]
    elif spec.get("requires_weapon"):
        extra["w"] = 1
    where[spell] = spell
    return add(spell, "active", turn, r, ring, old["name"], area, **extra)


def owner(spell):
    return next(t for t, d in TREES.items() for n in d["nodes"].values() if n.get("spell") == spell)


def title(spell):
    return next(n["name"] for d in TREES.values() for n in d["nodes"].values() if n.get("spell") == spell)


def link(*ids):
    for a, b in zip(ids, ids[1:]):
        if [a, b] not in edges and [b, a] not in edges:
            edges.append([a, b])


def leftovers(tree, area=False):
    """Passivas da classe ainda sem lugar, das mais simples às mais fortes."""
    marks = ("area_radius_pct", "zone_duration_pct", "zone_power_pct", "zone_rate_pct")
    out = []
    for n in sorted(TREES[tree]["nodes"].values(), key=lambda n: n["row"]):
        if n["type"] != "passive" or n["row"] == 0 or set(n["effects"]) == {"technique_cooldown_pct"}:
            continue
        if any(k in n["effects"] for k in marks) == area and (tree, n["name"]) not in used | RESERVED:
            out.append(n["name"])
    return out


RESERVED = {(tree, name) for i, f in enumerate(FRONTIERS) for tree, name in [f[2]]}
RESERVED |= {(c[0], p) for c in CLASSES for group in c[3:7] for p in group.split("|")}
RESERVED |= {("healer", "Ressurreição"), ("healer", "Portal de Volta"), ("healer", "Graça Eterna")}
named = [n for _, _, pair in PATHS for n, _ in pair] + [n for d in DOMAINS for n, _ in d[2]]
RESERVED |= {(t, n) for t in IDS for n in named}

for i, (cid, cname, actives, mid, left, right, tops) in enumerate(CLASSES):
    spells = actives.split()
    mid, left, right, tops = (g.split("|") for g in (mid, left, right, tops))
    row0 = next(n["name"] for n in TREES[cid]["nodes"].values() if n["row"] == 0 and n["max_rank"] == 5)
    p = cid + "_"
    small = lambda key, off, r, name: add_passive(p + key, "small", i + off, r, 1, cid, name, cname)
    add_passive(p + "start", "start", i, 1000, 1, cid, row0, cname)
    small("m1", 0, 940, mid[0])
    small("l1", -.2, 952, left[0]), small("r1", .2, 952, right[0])
    small("l2", -.33, 905, left[1]), small("r2", .33, 905, right[1])
    add_active(spells[0], i, 885, 1, cname)
    add_active(spells[1], i - .34, 845, 1, cname)
    add_active(spells[2], i + .34, 845, 1, cname)
    small("m2", -.15, 838, mid[1]), small("m3", .15, 838, mid[2])
    small("l3", -.37, 785, left[2]), small("r3", .37, 785, right[2])
    add_passive(p + "n1", "notable", i, 795, 1, cid, tops[0], cname)
    add_passive(p + "n2", "notable", i, 722, 1, cid, tops[1], cname)
    link(p + "start", p + "m1", spells[0], p + "m2", p + "n1", p + "m3", spells[0])
    link(p + "start", p + "l1", p + "l2", spells[1], p + "l3")
    link(p + "start", p + "r1", p + "r2", spells[2], p + "r3")
    link(p + "l3", p + "n1", p + "r3")
    link(p + "n1", p + "n2")
    if len(spells) > 3:
        add_active(spells[3], i - .2, 748, 1, cname)
        link(p + "n1", spells[3], p + "n2")
    for spell in spells:
        if spell in TWISTS:
            tree, name, text, fx, off, r = TWISTS[spell]
            add(p + "twist_" + spell, "notable", i + off, r, 1, name, cname, d=text, fx=fx, o=[tree], new=1, of=spell)
            link(spell, p + "twist_" + spell)

for i, (fname, actives, (tree, top), plus, _why) in enumerate(FRONTIERS):
    a, b = IDS[i], IDS[(i + 1) % 16]
    spells, p, at = actives.split(), "f%d_" % i, i + .5
    pick = lambda t, key, off, r: add_passive(p + key, "small", at + off, r, 2, t, leftovers(t)[0], fname)
    pick(a, "in", 0, 735)
    add_active(spells[0], at - .27, 690, 2, fname)
    add_active(spells[1], at + .27, 690, 2, fname)
    pick(a, "l", -.27, 625), pick(b, "r", .27, 625)
    add_passive(p + "top", "notable", at, 645, 2, tree, top, fname, plus)
    pick(b, "out", 0, 590)
    link(a + "_r3", p + "in", b + "_l3")
    link(p + "in", spells[0], p + "l", p + "out", p + "r", spells[1], p + "in")
    link(spells[0], p + "top", spells[1]), link(p + "top", p + "out")
    if len(spells) > 2:
        add_active(spells[2], at, 690, 2, fname)
        link(p + "in", spells[2], p + "top")
    if i == 2:
        add_passive(p + "gate", "small", at + .13, 716, 2, "healer", "Portal de Volta", fname)
        link(spells[2], p + "gate")
    for j, (name, text, old, fx) in enumerate(CONVERTED.get(i, [])):
        off = (-.4, .4)[j]
        add(p + "c%d" % j, "notable", at + off, 662, 2, name, fname, d=text, fx=fx, o=[owner(old)], from_=title(old))
        link(spells[j], p + "c%d" % j, p + "top")
        where[old] = p + "c%d" % j

# O cinturão liga as fronteiras: dá para contornar a roda sem voltar à borda.
for i, cid in enumerate(IDS):
    add("belt%d" % i, "small", i, 640, 2, "Elo de " + CLASSES[i][1], "Cinturão", e={"skill_power_pct": .01}, o=[], new=1)
    link("f%d_r" % ((i - 1) % 16), "belt%d" % i, "f%d_l" % i)
    link(cid + "_n2", "belt%d" % i)

for k, (pname, actives, tops) in enumerate(PATHS):
    spells, p, at, tree = actives.split(), "p%d_" % k, 2 * k, IDS[2 * k]
    generic = lambda key, off, r, name, e: add(p + key, "small", at + off, r, 3, name, pname, e=e, o=[], new=1)
    generic("l", -.5, 545, "Técnica", {"skill_power_pct": .02})
    generic("r", .5, 545, "Técnica", {"skill_power_pct": .02})
    link("f%d_out" % ((2 * k - 1) % 16), p + "l"), link("f%d_out" % (2 * k), p + "r")
    span = {2: (-.36, .36), 3: (-.6, 0, .6), 4: (-.75, -.25, .25, .75), 5: (-.8, -.42, 0, .42, .8)}[len(spells)]
    for spell, off in zip(spells, span):
        add_active(spell, at + off, 488 + (18 if off == 0 or abs(off) == .25 else 0), 3, pname)
        if off <= 0:
            link(p + "l", spell)
        if off >= 0:
            link(p + "r", spell)
    area = [(tree, n) for n in leftovers(tree, True)] + [(IDS[2 * k + 1], n) for n in leftovers(IDS[2 * k + 1], True)]
    for key, off, r in (("a", -.36, 436), ("b", .36, 436), ("s", -.85, 428), ("e", .85, 428)):
        add_passive(p + key, "small", at + off, r, 3, *area.pop(0), pname)
    add(p + "n1", "notable", at - .3, 392, 3, tops[0][0], pname, e=tops[0][1], o=[])
    add(p + "n2", "notable", at + .3, 392, 3, tops[1][0], pname, e=tops[1][1], o=[])
    generic("out", 0, 420, "Cadência", {"cooldown_reduction_pct": .03})
    half = [s for s, o in zip(spells, span) if o < 0], [s for s, o in zip(spells, span) if o > 0]
    link(half[0][-1], p + "a", p + "n1", p + "out", p + "n2", p + "b", half[1][0])
    link(half[0][0], p + "s", p + "a"), link(half[1][-1], p + "e", p + "b")
for k in range(8):
    link("p%d_e" % k, "p%d_s" % ((k + 1) % 8))

for d, (dname, actives, tops, (kname, gain, price)) in enumerate(DOMAINS):
    spells, p, at = actives.split(), "d%d_" % d, 4 * d + 1
    generic = lambda key, off, r, name, e: add(p + key, "small", at + off, r, 4, name, dname, e=e, o=[], new=1)
    generic("l", -1, 335, "Domínio", {"skill_power_pct": .025})
    generic("r", 1, 335, "Domínio", {"skill_power_pct": .025})
    link("p%d_n1" % (2 * d), p + "l", "p%d_n2" % (2 * d)), link("p%d_n1" % (2 * d + 1), p + "r", "p%d_n2" % (2 * d + 1))
    span = (-.55, .55) if len(spells) == 2 else (-.85, 0, .85)
    for spell, off in zip(spells, span):
        add_active(spell, at + off, 285, 4, dname)
        if off <= 0:
            link(p + "l", spell)
        if off >= 0:
            link(p + "r", spell)
    add(p + "n1", "notable", at - .7, 228, 4, tops[0][0], dname, e=tops[0][1], o=[])
    add(p + "n2", "notable", at + .7, 228, 4, tops[1][0], dname, e=tops[1][1], o=[])
    add(KEYS[kname][0], "keystone", at, 215, 4, kname, dname, gain=gain, price=price, o=[], new=1)
    generic("out", 0, 163, "Cadência", {"cooldown_reduction_pct": .04})
    link(spells[0], p + "n1", KEYS[kname][0], p + "n2", spells[-1]), link(p + "n1", p + "out", p + "n2")
    generic("belt", 2, 262, "Fôlego", {"max_hp": 12, "max_mana": 12, "max_stamina": 12})
for d in range(4):
    link("d%d_n2" % d, "d%d_belt" % d, "d%d_n1" % ((d + 1) % 4))

add("heart", "notable", 0, 0, 5, "Coração do Trono", "Trono Partido", e={"skill_power_pct": .1}, o=[], new=1)
KEY_ICONS = {"Juramento de Ferro": "item:iron_shield", "Voz da Legião": "spell:raise_skeleton", "Mente sobre Carne": "spell:mana_shield",
             "Reflexo Perfeito": "spell:archer_roll", "Técnica Pura": "spell:warrior_execution", "Sexto Sentido": "spell:quick_recovery",
             "Elementos em Choque": "spell:prism_shards", "Sangue por Poder": "spell:red_tithe", "Segunda Origem": "spell:town_portal",
             "Ressurreição": "spell:paladin_divine_shield"}
ring = []
for j, item in enumerate(CENTER):
    turn = 2 * j
    if item[0] == "active":
        ring.append(add_active(item[1], turn, 104, 5, "Trono Partido"))
    else:
        nid = KEYS[item[1]][0]
        ring.append(add(nid, "keystone", turn, 104, 5, item[1], "Trono Partido", gain=item[2], price=item[3], o=[], new=1))
        if item[1] == "Segunda Origem":
            nodes[nid]["c"] = 5
        if item[1] == "Ressurreição":
            nodes[nid].pop("new"), nodes[nid].update(o=["healer"])
# As pedras-chave só pendem do coração: ninguém compra uma para passar.
for nid in ring:
    link("heart", nid)
for d in range(4):
    link("d%d_out" % d, "heart")
for old, (new, _gain, _why) in MERGED.items():
    where[old] = new

# ------------------------------------------------------------------ conferência

by_name = {}
for n in nodes.values():
    by_name.setdefault(n["n"], n["id"])
    if n.get("e"):
        n["d"] = describe(n["e"])
        n["i"] = next((ICON_IDS[EFFECT_ICONS[k]] for k in n["e"] if k in EFFECT_ICONS and EFFECT_ICONS[k] in ICON_IDS), None)
    elif n["k"] == "active":
        n["i"] = ICON_IDS["spell:" + n["s"]]
    if "from_" in n:
        n["from"] = n.pop("from_")
        n["i"] = ICON_IDS["spell:" + next(s for s, to in where.items() if to == n["id"])]
    if "of" in n:
        n["i"] = ICON_IDS["spell:" + n["of"]]
    if n["k"] == "keystone":
        n["i"] = ICON_IDS[KEY_ICONS[n["n"]]]

today = [(t, n) for t, d in TREES.items() for n in d["nodes"].values()]
spells_now = [n["spell"] for _, n in today if n["type"] == "active"]
for s in spells_now:
    if where.get(s) not in nodes:
        problems.append("habilidade sem lugar: " + s)
if len(where) != len(spells_now):
    problems.append("habilidades: %d colocadas, %d no jogo" % (len(where), len(spells_now)))

around = {k: [] for k in nodes}
for a, b in edges:
    if a not in nodes or b not in nodes:
        problems.append("ligação quebrada: %s-%s" % (a, b))
        continue
    around[a].append(b), around[b].append(a)


def paths_from(sources):
    dist, back, queue = {s: 0 for s in sources}, {}, [(0, s) for s in sources]
    while queue:
        d, at = heapq.heappop(queue)
        if d > dist[at]:
            continue
        for to in around[at]:
            if nodes[to]["k"] == "start" and to not in sources:
                continue
            new = d + nodes[to]["c"]
            if new < dist.get(to, 1e9):
                dist[to], back[to] = new, at
                heapq.heappush(queue, (new, to))
    return dist, back


to_center, to_next = [], []
for i, cid in enumerate(IDS):
    dist, _ = paths_from([cid + "_start"])
    lost = [n for n in nodes if n not in dist and nodes[n]["k"] != "start"]
    if lost:
        problems.append("%s não alcança %s" % (cid, lost[:5]))
    to_center.append(min(dist[r] for r in ring))
    to_next.append(dist[IDS[(i + 1) % 16] + "_n1"])

flat = list(nodes.values())
for i, a in enumerate(flat):
    for b in flat[i + 1:]:
        gap = math.hypot(a["x"] - b["x"], a["y"] - b["y"])
        big = {"active": 21, "notable": 17, "keystone": 21, "start": 24, "small": 10}
        if gap < big[a["k"]] + big[b["k"]] + 3:
            problems.append("nós encostados (%.0f): %s e %s" % (gap, a["id"], b["id"]))

effects_now, effects_new = {}, {}
for t, n in today:
    for k in n.get("effects", {}):
        effects_now.setdefault(k, []).append(t)
for n in nodes.values():
    for k in n.get("e", {}):
        effects_new[k] = effects_new.get(k, 0) + 1
gone = [k for k in effects_now if k not in effects_new and k not in ("technique_cooldown_pct", "self_resurrect", "resurrect_cd_pct", "resurrect_hp_pct")]
if gone:
    problems.append("efeitos sem lugar: " + ", ".join(gone))

routes = []
for name, cid, level, goals in ROUTES:
    owned, spent = {cid + "_start"}, 0
    ids = []
    for goal in goals:
        target = goal if goal in nodes else by_name.get(goal)
        if target is None:
            problems.append("rota %s: %s não existe" % (name, goal))
            continue
        ids.append(target)
        dist, back = paths_from(owned)
        at = target
        while at not in owned:
            owned.add(at)
            spent += nodes[at]["c"]
            at = back[at]
    if spent > 2 * (level - 1):
        problems.append("rota %s custa %d, nível %d dá %d" % (name, spent, level, 2 * (level - 1)))
    routes.append({"n": name, "c": cid, "l": level, "to": ids, "min": spent})

kinds = {}
for n in nodes.values():
    kinds[n["k"]] = kinds.get(n["k"], 0) + 1
facts = {
    "nodes": len(nodes), "kinds": kinds, "edges": len(edges),
    "total": sum(n["c"] * (5 if n["k"] == "active" else 1) for n in nodes.values()),
    "center": [min(to_center), max(to_center)], "next": [min(to_next), max(to_next)],
    "oldNodes": len(today), "oldActives": len(spells_now),
    "oldTotal": sum(n["max_rank"] * n["cost"] for _, n in today),
    "cadence": sum(1 for _, n in today if set(n.get("effects", {})) == {"technique_cooldown_pct"}),
    "placed": len(used), "ringCount": {g: sum(1 for n in nodes.values() if n["g"] == g) for g in GATES},
    "ringActives": {g: sum(1 for n in nodes.values() if n["g"] == g and n["k"] == "active") for g in GATES},
}
dropped = [(t, n["name"]) for t, n in today if n["type"] == "passive" and set(n["effects"]) != {"technique_cooldown_pct"}
           and (t, n["name"]) not in used and n["name"] not in by_name and n["name"] != "Graça Eterna"]
facts["dropped"] = len(dropped)

data = {
    "nodes": flat, "edges": edges, "gates": GATES, "routes": routes, "facts": facts,
    "classes": [{"id": c[0], "n": c[1]} for c in CLASSES],
    "frontiers": [{"n": f[0], "why": f[4]} for f in FRONTIERS],
    "paths": [p[0] for p in PATHS], "domains": [d[0] for d in DOMAINS],
    "labels": {k: [LABELS[k], int(k.endswith("_pct") or k in PERCENT), int(k in NEGATIVE)] for k in effects_new},
    "merged": [{"old": title(k), "from": owner(k), "to": m[0], "gain": m[1], "why": m[2]} for k, m in MERGED.items()],
    "spells": [{"n": title(s), "c": owner(s), "to": where.get(s)} for s in spells_now],
    "effects": sorted(({"n": LABELS.get(k, k), "now": len(v), "trees": len(set(v)), "new": effects_new.get(k, 0)}
                       for k, v in effects_now.items() if k != "technique_cooldown_pct"), key=lambda e: -e["now"]),
}
# ------------------------------------------------------------------ dados do jogo

SCHOOL = {tree: TREES[tree]["skill"] for tree in IDS}


def game_node(n):
    """O nó como o PerkSystem o lê (campos no topo de scripts/globals/perk_system.gd)."""
    out = {"name": n["n"], "kind": n["k"], "type": "active" if n["k"] == "active" else "passive",
           "ring": n["g"], "area": n["a"], "pos": [n["x"], n["y"]], "cost": n["c"]}
    if n["o"]:
        out["origins"] = n["o"]
        out["skill"] = SCHOOL[n["o"][0]]
    if n["k"] == "active":
        spell = n["s"]
        old = next(o for d in TREES.values() for o in d["nodes"].values() if o.get("spell") == spell)
        out.update(spell=spell, max_rank=5, rank_scaling=old["rank_scaling"], description=n["d"])
        if SPELLS[spell].get("skill") in Stats:
            out["skill"] = SPELLS[spell]["skill"]
        element = SPELLS[spell].get("element") or ELEMENT_OF.get(spell) or {"shadow": "shadow", "holy": "holy", "nature": "nature", "elemental": "arcane"}.get(out["skill"], "")
        if element:
            out["element"] = element
        if n["m"]:
            out["traits"] = [gain for _, gain in n["m"]]
        if spell in GAINS:
            out["rank_spell"] = {str(rank): patch for rank, patch in GAINS[spell].items()}
        if spell == "chain_lightning":
            out["cooldown_perks"] = sorted(k for k, o in nodes.items() if o["n"] in chain and "sorcerer" in o["o"])
            out["description"] += " Compre Centelha, Estática, Mana Selvagem e Reação em Cadeia e segure o botão para repetir sem recarga enquanto houver mana."
    elif n["k"] == "keystone":
        out.update(description=n["gain"], price=n["price"], effects=KEYS[n["n"]][1], icon=KEY_ICONS[n["n"]])
    else:
        out["effects"] = dict(n.get("e") or n["fx"])
        if "fx" in n:
            out["description"] = n["d"]
            out["icon"] = "spell:" + (n.get("of") or next(s for s, to in where.items() if to == n["id"]))
        if n["n"] in chain and "sorcerer" in n["o"]:
            out["effects"]["technique_cooldown_pct"] = chain[n["n"]]
    return out


Stats = set(SCHOOL.values())
game = {
    "nodes": {k: game_node(n) for k, n in nodes.items()}, "links": edges,
    "rings": [{"ring": g, "points": need, "name": RING_NAMES[g]} for g, need in GATES.items()],
    "classes": IDS,
    # Rótulos do quadro: [nome, x, y, tamanho].
    "labels": [[c[1], *spot(i, 1062), 30] for i, c in enumerate(CLASSES)] +
              [[p[0], *spot(2 * i, 352), 15] for i, p in enumerate(PATHS)] +
              [[d[0], *spot(4 * i + 1, 118), 15] for i, d in enumerate(DOMAINS)],
}
for tree, names in REACTIVE.items():
    missing = [n for n in names if not any(o["n"] == n and tree in o["o"] and any(k.startswith(("vs_", "react_", "state_")) for k in o.get("e", {})) for o in nodes.values())]
    if missing:
        problems.append("reação sem nó: %s %s" % (tree, missing))


def causes(o, out):
    """Estados que uma técnica (ou talento) deixa no inimigo."""
    if isinstance(o, list):
        for v in o:
            causes(v, out)
    elif isinstance(o, dict):
        kind = {"fire": B, "ice": C, "water": W, "poison": P, "blood": D}.get(o.get("element"))
        out |= {kind} if kind else set()
        out |= {key for mark, key in (("bleed", D), ("poison", P), ("venom", P), ("wets", W), ("slow", S), ("stun", S), ("curse", M),
                                      ("bleed_chance", D), ("far_mark_time", M)) if o.get(mark)}
        if o.get("kind") == "slow":
            out.add(S)
        if o.get("element") == "shadow" and "dps" in o:
            out.add(M)
        for k, v in o.items():
            if k not in ("vfx", "tint", "color"):
                causes(v, out)
    return out


# Um talento contra um estado só serve se a própria classe causa esse estado.
for tree in IDS:
    own = [n for n in nodes.values() if tree in n["o"]]
    able = set().union(*(causes([SPELLS.get(n.get("s"), {}), n.get("e", {})], set()) for n in own))
    for n in own:
        for key in n.get("e", {}):
            if key.startswith("vs_") and key not in able:
                problems.append("a classe não causa isso: %s / %s (%s)" % (tree, n["n"], key))
if len(chain) != 4 or abs(sum(chain.values()) - 1) > 1e-6:
    problems.append("Corrente de Raios: %s" % chain)
if set(KEYS) != {n["n"] for n in nodes.values() if n["k"] == "keystone"}:
    problems.append("pedras-chave sem efeito")

print(json.dumps(facts, ensure_ascii=False))
print("passivas que saem:", ", ".join("%s (%s)" % (n, t) for t, n in dropped))
for r in routes:
    print("rota: %s, nível %d, caminho %d pontos" % (r["n"], r["l"], r["min"]))
print("\n".join("PROBLEMA " + p for p in problems) or "nada ficou de fora")
if "--check" not in sys.argv and not problems:
    with open(os.path.join(ROOT, "data", "perks", "wheel.json"), "w", encoding="utf8", newline="\n") as f:
        rows = lambda items: ",\n\t\t".join(items)
        text = lambda v: json.dumps(v, ensure_ascii=False)
        f.write('{\n\t"nodes": {\n\t\t%s\n\t},\n' % rows('"%s": %s' % (k, text(n)) for k, n in game["nodes"].items()))
        f.write(",\n".join('\t"%s": %s' % (k, text(game[k])) for k in ("rings", "classes", "labels", "links")) + "\n}\n")
    with open(os.path.join(DOCS, "arvore-dados.js"), "w", encoding="utf8", newline="\n") as f:
        f.write("// Gerado por tools/build_skill_wheel.py. Não edite à mão.\nconst ROOT = %s;\n" % json.dumps(data, ensure_ascii=False, separators=(",", ":")))
sys.exit(bool(problems))
