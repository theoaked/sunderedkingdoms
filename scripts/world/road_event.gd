extends RefCounted
## Base de um encontro ao acaso. O RoadEvents chama `step` a cada 0,25 s;
## cada tipo sobrescreve `start`, `tick`, `page`, `choose`, `closed` e `killed`.
##
## Fim: `leave()` manda as pessoas embora andando e o encontro termina quando
## saem da tela; `clear()` tira tudo na hora.

## Carregados na hora: `preload` aqui fecharia um círculo com o GameMap.
const ENEMY := "res://scenes/enemies/enemy.tscn"
const EVENT_ENEMY := "res://scripts/enemies/event_enemy.gd"
static var LEAVE := Lang.dict({"label": "Até logo.", "action": "close"})
const POTIONS := ["small_health_potion", "health_potion"]
## Longe assim, o jogador deixou o encontro para trás.
const LEFT_BEHIND := 34
const SEEN := 9
const FADE_AFTER := 25.0
## Quem assalta, quem caça e quem se levanta da terra, por bioma.
const HUMANS := {"forest": "bandit", "plains": "bandit", "desert": "nomad_raider", "snow": "bandit"}
const BEASTS := {"forest": "wolf", "plains": "plains_wolf", "desert": "giant_scorpion", "snow": "snow_wolf"}
const UNDEAD := {"forest": "skeleton", "plains": "skeleton", "desert": "sand_skeleton", "snow": "frost_skeleton"}

var director: RoadEvents
var id := ""
var info: Dictionary = {}
var cell := Vector2i.ZERO
var biome := "forest"
## Uniforme e cores da cidade com corte mais perto.
var style := "bastiao"
var town: Dictionary = {}
var level := 1
## O jogador chegou a ver? Só assim conta no dia.
var met := false
var over := false
var leaving := false
var talking := false
var age := 0.0
var phase := ""
## Quanto o encontro dura sem que o jogador se envolva.
var patience := 150.0

var people: Array = []
var mobs: Array = []
var props: Array = []
var _blocks: Array[Node2D] = []
var _left := 0.0

func setup(from: RoadEvents, event_id: String, data: Dictionary) -> void:
	director = from
	id = event_id
	info = data
	_settle(Grid.cell_of(player()))

func player() -> Node2D:
	return director.player

func _settle(at: Vector2i) -> void:
	cell = at
	var region := WorldRegions.region_at("overworld", at)
	biome = WorldRegions.biome(region)
	town = director.court_of(at)
	style = town.id
	if WorldRegions.is_safe(region):
		level = clampi(player().stats.level, 1, 40)
	else:
		level = WorldRegions.roll_level(region)

# ------------------------------------------------------------------ para os tipos

func start() -> bool:
	return false

func tick(_delta: float) -> void:
	pass

func page(_role: String) -> Dictionary:
	return {"lines": ["..."], "choices": [LEAVE]}

func choose(_role: String, _arg: String) -> bool:
	return false

func closed() -> void:
	pass

func killed(_enemy: Node) -> void:
	pass

# ------------------------------------------------------------------ ciclo

func step(delta: float) -> void:
	age += delta
	people = people.filter(func(p: Variant) -> bool: return is_instance_valid(p) and not p.is_queued_for_deletion())
	var me := Grid.cell_of(player())
	var nearest := 999
	for n: Variant in people + mobs + props:
		if is_instance_valid(n):
			nearest = mini(nearest, Grid.cell_distance(me, Grid.world_to_cell(n.global_position)))
	if nearest <= SEEN and not met:
		met = true
		if info.text.has("cue") and id != "pickpocket":
			toast(text("cue"))
	if leaving:
		_tick_leave(delta)
		return
	if nearest > LEFT_BEHIND or (age > patience and nearest > SEEN):
		clear()
		return
	if director.quest_busy():
		leave()
		return
	_keep_out_of_town()
	tick(delta)

## Os inimigos do encontro não entram na cidade atrás do jogador.
func _keep_out_of_town() -> void:
	for m: Variant in alive():
		if WorldRegions.is_safe(WorldRegions.region_at("overworld", m.get_cell())):
			_fade(m)

func _tick_leave(delta: float) -> void:
	_left += delta
	for p: Variant in people:
		if director.hidden(Grid.world_to_cell(p.global_position)):
			p.queue_free()
		elif _left > FADE_AFTER:
			p.vanish()
	people = people.filter(func(p: Variant) -> bool: return is_instance_valid(p) and not p.is_queued_for_deletion())
	if people.is_empty() and alive().is_empty():
		_drop_props()
		over = true

## Todos seguem o próprio caminho.
func leave() -> void:
	if leaving:
		return
	leaving = true
	_left = 0.0
	for m: Variant in alive():
		_fade(m)
	for p: Variant in people:
		if not is_instance_valid(p):
			continue
		var path := director.way_out(Grid.world_to_cell(p.global_position))
		if p is RoadActor:
			p.talks = false
			p.walk(path)
		else:
			p.voice.talks = false
			p.follows = false
			p.route = every(path, 3)

## Encerrado: o que ficou em cena some aos poucos.
func finish() -> void:
	for n: Variant in people:
		if is_instance_valid(n):
			n.vanish()
	people.clear()
	_drop_props()

## Tira tudo de uma vez, sem animação.
func clear() -> void:
	for n: Variant in people + alive():
		if is_instance_valid(n):
			Grid.release_all(n)
			n.queue_free()
	people.clear()
	mobs.clear()
	_drop_props()
	over = true

func _drop_props() -> void:
	for p: Variant in props:
		if is_instance_valid(p):
			p.queue_free()
	props.clear()
	for b in _blocks:
		Grid.release_all(b)
		b.queue_free()
	_blocks.clear()

func _fade(m: Node2D) -> void:
	mobs.erase(m)
	m.remove_from_group("enemy")
	Grid.release_all(m)
	m.set_physics_process(false)
	var fade := m.create_tween()
	fade.tween_property(m, "modulate:a", 0.0, 0.4)
	fade.tween_callback(m.queue_free)

# ------------------------------------------------------------------ peças

func alive() -> Array:
	return mobs.filter(func(m: Variant) -> bool: return is_instance_valid(m) and not m._dying and not m.is_queued_for_deletion())

func actor(role: String, title: String, look: String, at: Vector2i, mob := "") -> RoadActor:
	var a := RoadActor.make(self, role, title, look, mob)
	a.position = Grid.cell_to_world(at)
	director.add_child(a)
	people.append(a)
	return a

## Alguém que luta (ou foge) ao lado do jogador.
func ally(role: String, title: String, look: String, at: Vector2i, power := 1.0) -> RoadAlly:
	var a := RoadAlly.new()
	a.setup_person(RoadActor.make(self, role, title, look), look, level, player(), power)
	a.position = Grid.cell_to_world(Grid.nearest_free(at))
	director.get_parent().add_child(a)
	people.append(a)
	return a

func mob(kind: String, at: Vector2i, title := "", power := 1.0) -> Node2D:
	var e := (load(ENEMY) as PackedScene).instantiate()
	e.set_script(load(EVENT_ENEMY))
	e.enemy_id = kind
	e.level = level
	e.position = Grid.cell_to_world(Grid.nearest_free(at))
	if not title.is_empty():
		e.set_meta("title", title)
	director.get_parent().add_child(e)
	e.neutral = false
	if power != 1.0:
		e.stats.max_hp = roundi(e.stats.max_hp * power)
		e.stats.hp = e.stats.max_hp
		e.stats.refresh()
		e.attack_damage = roundi(e.attack_damage * sqrt(power))
		e.xp_reward = roundi(e.xp_reward * power)
	mobs.append(e)
	return e

## Já vê o jogador, de onde estiver.
func hunt(e: Node2D) -> void:
	e.aggro_range = maxf(e.aggro_range, 560.0)

func prop(kind: String, at: Vector2i, label := "", verb := "") -> QuestPoint:
	var p := QuestPoint.new()
	p.setup("", -1, {"kind": kind, "label": label, "verb": verb})
	# A reserva temporária acompanha o encontro e sai em _drop_props.
	at = Grid.nearest_free(at)
	block([at])
	p.position = Grid.cell_to_world(at)
	director.add_child(p)
	if verb.is_empty():
		p.remove_from_group("interactable")
		p.hide_prompt(true)
	props.append(p)
	return p

## Ninguém atravessa estas células enquanto o encontro durar.
func block(cells: Array) -> void:
	for c: Vector2i in cells:
		var b := Node2D.new()
		b.position = Grid.cell_to_world(c)
		director.add_child(b)
		Grid.reserve(c, b)
		_blocks.append(b)

## Uma célula a cada `gap`, para quem anda pela grade.
static func every(path: Array[Vector2i], gap: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in range(gap, path.size(), gap):
		out.append(path[i])
	if not path.is_empty():
		out.append(path[-1])
	return out

# ------------------------------------------------------------------ falas e valores

func text(key: String, values := {}) -> String:
	var raw: Variant = info.text[key]
	var line := String(tellings(key).pick_random() if raw is Array else raw)
	return line.format(values)

## As falas da lista que valem agora: texto solto ou {when, text}, com as
## condições de scripts/globals/story.gd.
func tellings(key: String) -> Array:
	return info.text[key].filter(func(l: Variant) -> bool: return l is String or Story.check(l.when)) \
		.map(func(l: Variant) -> String: return l if l is String else l.text)

func toast(line: String) -> void:
	EventBus.toast_requested.emit(line)

func distance_to(n: Node2D) -> int:
	return Grid.cell_distance(Grid.cell_of(player()), Grid.world_to_cell(n.global_position))

func inventory() -> Inventory:
	return player().get_node("Inventory")

## Unidade de valor do lugar: 11 no começo, perto de 140 no deserto fundo.
func coin(times := 1.0) -> int:
	return maxi(5, roundi((8.0 + level * 3.0) * times / 5.0) * 5)

func pay(gold: int) -> bool:
	return gold > 0 and inventory().spend_gold(gold)

func reward(gold: int, xp := 0.0) -> void:
	var parts: Array[String] = []
	if gold > 0:
		inventory().add_item("gold_coin", gold)
		parts.append(Lang.t("%d de ouro") % gold)
	if xp > 0.0:
		var base := roundi((20.0 + level * 8.0) * xp)
		player().stats.reward_xp(base)
		parts.append("%d XP" % roundi(base * GameOptions.xp_multiplier * (1.0 + GameClock.xp_bonus())))
	if not parts.is_empty():
		toast(Lang.t("Você recebeu ") + Lang.t(" e ").join(parts) + ".")

func potion() -> String:
	for item: String in POTIONS:
		if inventory().has_item(item):
			return item
	return ""

func court_rank() -> int:
	return Reputation.rank("court_" + town.id)

static func say(what: String, arg: String) -> Dictionary:
	return {"label": what, "action": "page", "arg": arg}

func talk(who: Node2D) -> void:
	EventBus.dialogue_requested.emit(who.voice if who is RoadAlly else who)

## Pode abrir a conversa sozinho? Não no meio de outra luta ou tela.
func can_stop_player() -> bool:
	return not player().get_tree().paused and not player().stats.is_dead and director._calm > 2.0
