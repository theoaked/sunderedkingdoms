extends RefCounted
## As três ferramentas do mundo (passo 5.5). Não ocupam a mochila nem um lugar
## de equipamento: cada uma é uma conquista da partida (flag FLAG + id).
##
##  hook     atravessa água estreita e puxa inimigos (habilidade `tool_hook`)
##  lantern  mostra paredes rachadas e espanta mortos-vivos (`tool_lantern`)
##  boots    andam na lava por um tempo e a esquiva deixa rastro de fogo
##
## Os lugares que elas abrem ficam em data/tool_spots.json (tool_spots.gd).

const FLAG := "ferramenta_"
const IDS: Array[String] = ["lantern", "hook", "boots"]
const SPELLS := {"hook": "tool_hook", "lantern": "tool_lantern"}

static var INFO := Lang.dict({
	"hook": {"name": "Gancho do Barqueiro", "got": "Atravessa água estreita nos mourões e puxa inimigos.",
		"missing": "Do outro lado há um mourão igual. Com um gancho e corda daria para atravessar."},
	"lantern": {"name": "Lanterna do Coveiro", "got": "Mostra paredes rachadas e espanta mortos-vivos.",
		"missing": "O vento passa por esta parede. Falta uma luz que mostre onde ela cede."},
	"boots": {"name": "Botas de Cinza", "got": "Andam na lava por alguns segundos, e a esquiva deixa rastro de fogo.",
		"missing": "A lava não deixa chegar perto."},
})

static func has(id: String) -> bool:
	return bool(GameState.get_flag(FLAG + id, false))

static func owned() -> Array[String]:
	return IDS.filter(has)

## Entrega a ferramenta e põe a habilidade dela na barra.
static func give(id: String) -> void:
	if has(id) or not INFO.has(id):
		return
	GameState.set_flag(FLAG + id, true)
	EventBus.toast_requested.emit("%s: %s" % [INFO[id].name, INFO[id].got])
	if SPELLS.has(id):
		PerkSystem.put_on_bar(SPELLS[id])
	EventBus.loadout_changed.emit()

## Habilidades das ferramentas que o jogador tem.
static func spells() -> Array[String]:
	var out: Array[String] = []
	for id: String in SPELLS:
		if has(id):
			out.append(SPELLS[id])
	return out
