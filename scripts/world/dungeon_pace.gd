extends Node
## Ritmo da masmorra (data/dungeon_pace.json, gerado por
## tools/build_dungeon_pace.gd): entrada calma, campeão no meio, sala de
## descanso e altares no caminho. Também guarda a aposta da expedição.
##
## APOSTA. Conta o XP e o ouro das criaturas abatidas desde a entrada (ou
## desde a última vez que se guardou). Em cada altar novo dá para guardar uma
## parte disso como prêmio extra (RATES) ou seguir, e o próximo altar oferece o
## dobro. Vencer o chefe paga sozinho. Cair perde só o extra: XP, ouro e itens
## já ganhos nunca entram na conta. Sair da masmorra guarda o que já valia.
##
## O estado fica na flag FLAG do GameState e vai no save.

const PATH := "res://data/dungeon_pace.json"
const FLAG := "expedicao"
const RATES := [0.1, 0.2, 0.4, 0.8]
## Ouro contado por abate, por nível da criatura.
const GOLD_PER_LEVEL := 1.5
const Altar := preload("res://scripts/world/altar.gd")

static var _data: Dictionary = {}

var map: Node2D
var plan: Dictionary = {}
var altars: Array[Node2D] = []
## Altar em que se renasce (o último aceso) ou null.
var lit: Node2D = null

static func plan_of(map_id: String) -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _data.get(map_id, {})

## Tira as criaturas da entrada e do descanso e marca o campeão. Roda antes de
## os pontos ficarem prontos.
static func prepare(p_map: Node, map_id: String) -> void:
	var p := plan_of(map_id)
	for id: String in p.get("quiet", []):
		var sp := p_map.get_node_or_null(id)
		if sp:
			p_map.remove_child(sp)
			sp.queue_free()
	var champion := p_map.get_node_or_null(String(p.get("champion", "-"))) as EnemySpawner
	if champion:
		champion.champion = true

static func here(tree: SceneTree) -> Node:
	return tree.get_first_node_in_group("dungeon_pace")

func setup(p_map: Node2D, map_id: String) -> void:
	map = p_map
	plan = plan_of(map_id)
	name = "DungeonPace"

func _ready() -> void:
	add_to_group("dungeon_pace")
	var list: Array = plan.get("altars", [])
	for i in list.size():
		var a := Altar.new()
		a.index = i
		a.pace = self
		a.position = map.to_local(Grid.cell_to_world(Vector2i(int(list[i][0]), int(list[i][1]))))
		map.add_child.call_deferred(a)
		altars.append(a)
	if String(state().get("map", "")) != map.map_id:
		_save({})
	EventBus.enemy_killed.connect(_on_killed)
	EventBus.boss_defeated.connect(_on_boss)
	EventBus.player_died.connect(_on_died)
	WorldManager.leaving_map.connect(_on_leaving)

# ------------------------------------------------------------------ aposta

func state() -> Dictionary:
	var s: Variant = GameState.get_flag(FLAG, {})
	return s if s is Dictionary else {}

func _save(s: Dictionary) -> void:
	if not s.is_empty():
		s.map = map.map_id
	GameState.set_flag(FLAG, s)

func _on_killed(enemy: Node, xp: int) -> void:
	if enemy == null or not map.is_ancestor_of(enemy):
		return
	var s := state().duplicate(true)
	s.xp = int(s.get("xp", 0)) + xp
	s.gold = float(s.get("gold", 0)) + float(enemy.get("level")) * GOLD_PER_LEVEL
	_save(s)

## Prêmio extra com a parte `rate`: {xp, gold}.
func prize(rate: float) -> Dictionary:
	var s := state()
	return {"xp": roundi(int(s.get("xp", 0)) * rate), "gold": roundi(float(s.get("gold", 0)) * rate)}

## Parte que este altar oferece agora.
func offer() -> float:
	return RATES[mini(int(state().get("step", 0)), RATES.size() - 1)]

func next_offer() -> float:
	return RATES[mini(int(state().get("step", 0)) + 1, RATES.size() - 1)]

## Há bônus recusado num altar, esperando o próximo ou o chefe?
func is_risking() -> bool:
	return int(state().get("step", 0)) > 0

func is_used(index: int) -> bool:
	return index in Array(state().get("used", [])).map(func(v: Variant) -> int: return int(v))

func _spend(index: int, s: Dictionary) -> void:
	var used: Array = s.get("used", [])
	used.append(index)
	s.used = used

## Guarda o prêmio do altar `index` e a conta recomeça do zero.
func bank(index: int) -> Dictionary:
	var won := prize(offer())
	var s := {"used": state().get("used", []).duplicate()}
	_spend(index, s)
	_save(s)
	_pay(won)
	return won

## Segue com o prêmio crescendo.
func press_on(index: int) -> void:
	var s := state().duplicate(true)
	s.step = int(s.get("step", 0)) + 1
	_spend(index, s)
	_save(s)

func _pay(won: Dictionary) -> void:
	if int(won.xp) <= 0 and int(won.gold) <= 0:
		return
	var player := get_tree().get_first_node_in_group("player")
	(player.get_node("Stats") as Stats).reward_xp(int(won.xp))
	if int(won.gold) > 0:
		player.get_node("Inventory").add_item("gold_coin", int(won.gold))
	EventBus.toast_requested.emit(Lang.t("Bônus da expedição: +%d XP e %d de ouro.") % [won.xp, won.gold])

func _on_boss(_id: String, _map: String) -> void:
	var won := prize(offer())
	_save({"used": state().get("used", [])})
	_pay(won)

func _on_died() -> void:
	if int(state().get("step", 0)) > 0:
		var lost := prize(RATES[int(state().step) - 1])
		EventBus.toast_requested.emit(Lang.t("Você caiu e perdeu o bônus da expedição: %d XP e %d de ouro.") % [lost.xp, lost.gold])
	# Os altares voltam a valer: a nova tentativa aposta do começo.
	_save({})

func _on_leaving() -> void:
	var step := int(state().get("step", 0))
	if step > 0:
		_pay(prize(RATES[mini(step, RATES.size()) - 1]))
	GameState.set_flag(FLAG, {})

# ------------------------------------------------------------------ nova tentativa

func light(altar: Node2D) -> void:
	if lit == null or altar.index >= lit.index:
		lit = altar

## Volta ao último altar aceso: quem estava em luta vai para casa com a vida
## cheia, e o que já foi abatido continua abatido.
func retry(player: Node2D) -> void:
	for sp: EnemySpawner in map.find_children("*", "EnemySpawner", true, false):
		sp.reset_fight()
	for p: Node in get_tree().get_nodes_in_group("boss_patterns"):
		p.stop()
	var cell := Grid.nearest_free(Grid.world_to_cell(lit.global_position) + Vector2i.DOWN, player)
	player.revive_at(Grid.cell_to_world(cell))
	WorldManager.start_life()
