extends RefCounted
## Ritmo da luta: o que faz alternar básico e técnica valer mais que segurar
## um botão. Só números e contas; quem aplica é Stats, player.gd, SpellCaster e
## ItemTriggers. O sim_balance_v9 usa estas mesmas funções.
##
##  - Em luta (ItemTriggers.in_combat), vigor e mana voltam devagar.
##  - O golpe básico gasta vigor. Acertar uma técnica de vigor devolve parte
##    da barra, uma vez por uso. Acertar a magia básica devolve mana.
##  - Sem vigor o básico ainda sai, com `TIRED` da força.
##  - Com o nível, o básico perde força e as técnicas ganham (`basic_power`,
##    `technique_power`). No nível 1 nada muda: ainda não há técnicas.

## Parte da regeneração que continua em luta: do nível 1 ao `SLOW_LEVEL`.
const REGEN_START := 0.8
const REGEN_END := 0.35
const SLOW_LEVEL := 30.0
const TIRED := 0.5
const HINT_FLAG := "dica_folego"

const FULL_LEVEL := 50.0
const BASIC_LOSS := 0.36
## Ganho das técnicas no FULL_LEVEL, por trilha da skill.
const TECHNIQUE_GAIN := {"melee": 0.8, "ranged": 0.75, "magic": 0.12}
## Quanto o golpe básico custa a mais por nível.
const COST_PER_LEVEL := 0.012

static func regen(level: int) -> float:
	return lerpf(REGEN_START, REGEN_END, clampf((level - 1) / (SLOW_LEVEL - 1.0), 0.0, 1.0))

static func _grown(level: int) -> float:
	return clampf((level - 1) / (FULL_LEVEL - 1.0), 0.0, 1.0)

static func basic_power(level: int) -> float:
	return 1.0 - BASIC_LOSS * _grown(level)

static func technique_power(level: int, track: String) -> float:
	return 1.0 + float(TECHNIQUE_GAIN.get(track, 0.0)) * _grown(level)

static func attack_cost(base: float, level: int) -> float:
	return base * (1.0 + COST_PER_LEVEL * (level - 1))

## Vigor devolvido pelo primeiro acerto de uma técnica de vigor.
static func stamina_back(full: float) -> float:
	return 8.0 + full * 0.08

## Mana devolvida por acerto da magia básica.
static func mana_back(full: float) -> float:
	return 1.5 + full * 0.005

## Aviso dado uma vez por personagem, na primeira vez que o vigor acaba.
static func teach() -> void:
	if not GameState.get_flag(HINT_FLAG, false):
		GameState.set_flag(HINT_FLAG, true)
		EventBus.toast_requested.emit(Lang.t("Sem vigor, o ataque básico sai com metade da força. Acertar uma técnica devolve vigor."))
