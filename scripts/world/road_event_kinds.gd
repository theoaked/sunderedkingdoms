extends RefCounted
## Os encontros de data/road_events.json, um por classe. Ferramentas e ciclo
## na base (road_event.gd). Para criar um: ficha no JSON, classe aqui e a
## linha em `make`; tools/check_road_events.gd cobra um roteiro de teste.

const Base := preload("res://scripts/world/road_event.gd")
const Wisp := preload("res://scripts/world/road_wisp.gd")

static func make(id: String) -> RefCounted:
	match id:
		"patrol": return Patrol.new()
		"robbers": return Robbers.new()
		"wreck": return Wreck.new()
		"merchant": return Merchant.new()
		"wounded": return Wounded.new()
		"pilgrims": return Pilgrims.new()
		"skirmish": return Skirmish.new()
		"chase": return Chase.new()
		"toll": return Toll.new()
		"hunter": return Hunter.new()
		"wisp": return Lights.new()
		"pickpocket": return Pickpocket.new()
		"herald": return Herald.new()
		"musician": return Musician.new()
		"dice": return Dice.new()
		"dispute": return Dispute.new()
	return Base.new()

# ==================================================================== estrada

## Três soldados cruzam a estrada, lutam com o que aparecer e, para quem tem
## nome na corte, acompanham o jogador por um trecho.
class Patrol extends Base:
	const TRECHO := 90.0
	var _with := 0.0

	func start() -> bool:
		var from := director.far_street()
		if from == Vector2i.MAX:
			return false
		_settle(from)
		var path := Grid.find_path(from, Grid.cell_of(player()), null, true)
		if path.size() < 8:
			return false
		# Vêm até o jogador e seguem adiante pelo outro lado.
		var beyond := path.duplicate()
		beyond.append_array(director.way_out(path[-1]))
		for i in 3:
			var a := ally("captain" if i == 0 else "soldier", Lang.t("Capitão da patrulha") if i == 0 else Lang.t("Soldado"),
				"folk_patrol_" + style, path[mini(2 * (2 - i), path.size() - 1)])
			a.route = every(beyond, 4)
		return true

	func tick(delta: float) -> void:
		if people.is_empty():
			over = true
			return
		var lead: RoadAlly = people[0]
		if phase.is_empty() and distance_to(lead) <= 7:
			phase = "seen"
			lead.say(text("hail"))
		if phase == "with":
			_with += delta
			if _with >= TRECHO:
				lead.say(text("back"))
				leave()
		elif people.all(func(p: RoadAlly) -> bool: return p.route.is_empty()):
			leave()

	func page(_role: String) -> Dictionary:
		var bye := {"label": Lang.t("Boa ronda."), "action": "close"}
		match phase:
			"road":
				var r := WorldRegions.level_range(WorldRegions.region_at("overworld", cell))
				return {"lines": [text("road", {"low": r.x, "high": r.y})], "choices": [bye]}
			"with", "asked":
				return {"lines": [text("join" if phase == "with" else "refuse")], "choices": [bye]}
		return {"lines": [text("greet")], "choices": [say(Lang.t("Como está a estrada?"), "road"),
			say(Lang.t("Podem me acompanhar?"), "join"), bye]}

	func choose(_role: String, arg: String) -> bool:
		if arg == "join":
			phase = "with" if court_rank() >= 1 else "asked"
			for p: RoadAlly in people:
				p.follows = phase == "with"
		else:
			phase = arg
		return true

	func closed() -> void:
		if phase != "with":
			phase = "seen"

## Dois ou três bandidos vêm até o jogador e cobram para deixá-lo passar.
class Robbers extends Base:
	const GIVE_UP := 40.0
	var _toll := 0
	var _repath := 0.0
	var _chase := 0.0

	func start() -> bool:
		var from := director.far_street()
		if from == Vector2i.MAX:
			return false
		_settle(from)
		var spots := director.ring(from, 2 if player().stats.level < 10 else 3, 0, 2)
		for i in spots.size():
			var a := actor("leader" if i == 0 else "thug", Lang.t("Assaltante"), "", spots[i], HUMANS[biome])
			a.speed = 96.0
		phase = "coming"
		return true

	func tick(delta: float) -> void:
		match phase:
			"coming": _come(delta)
			"fight":
				_chase += delta
				if alive().is_empty():
					toast(text("won"))
					over = true
				elif alive().all(func(m: Node2D) -> bool: return distance_to(m) > 16) or _chase > 90.0:
					toast(text("lost"))
					leave()

	func _come(delta: float) -> void:
		var lead: RoadActor = people[0]
		_chase += delta
		if WorldRegions.is_safe(WorldRegions.region_at("overworld", Grid.cell_of(player()))) or _chase > GIVE_UP:
			if met:
				toast(text("lost"))
			leave()
			return
		if met and not lead.has_meta("hailed"):
			lead.set_meta("hailed", true)
			lead.say(text("hail"))
		if distance_to(lead) <= 2 and can_stop_player():
			for p: RoadActor in people:
				p.stop()
			talk(lead)
			return
		_repath -= delta
		if _repath <= 0.0:
			_repath = 1.0
			var spots := director.ring(Grid.cell_of(player()), people.size(), 1, 2)
			for i in people.size():
				people[i].walk_to(spots[i])

	func page(_role: String) -> Dictionary:
		var purse := inventory().gold
		match phase:
			"paid", "poor", "scared":
				return {"lines": [text(phase)], "choices": [{"label": Lang.t("Seguir caminho."), "action": "close"}]}
		_toll = mini(purse, clampi(roundi(purse * 0.12), coin(1.2), coin(4.0)))
		var choices: Array = []
		if _toll > 0:
			choices.append(say(Lang.t("Pagar %d de ouro.") % _toll, "pay"))
		else:
			choices.append(say(Lang.t("Mostrar os bolsos vazios."), "poor"))
		if player().stats.level >= level + 8:
			choices.append(say(Lang.t("Vocês sabem com quem estão falando?"), "scare"))
		choices.append(say(Lang.t("Lutar."), "fight"))
		return {"lines": [text("greet", {"gold": _toll}), text("warn")], "choices": choices}

	func choose(_role: String, arg: String) -> bool:
		match arg:
			"pay":
				if pay(_toll):
					phase = "paid"
			"poor": phase = "poor"
			"scare": phase = "scared"
			"fight": return false
		return true

	func closed() -> void:
		if phase == "coming":
			_attack()
		elif phase != "fight":
			leave()

	func _attack() -> void:
		phase = "fight"
		_chase = 0.0
		people[0].say(text("fight"))
		toast(text("fight"))
		var spots: Array = people.map(func(p: RoadActor) -> Vector2i: return p.get_cell())
		for p: RoadActor in people:
			p.queue_free()
		people.clear()
		for at: Vector2i in spots:
			hunt(mob(HUMANS[biome], at, Lang.t("Assaltante")))

## Carroça tombada com os atacantes por perto. Limpo o lugar, o dono sai do
## mato e o jogador decide o que fazer com a carga.
class Wreck extends Base:
	var _wreck: QuestPoint

	func start() -> bool:
		var road := director.far_street()
		if road == Vector2i.MAX:
			return false
		var at := director.roadside(road, 3)
		if at == Vector2i.MAX:
			return false
		_settle(at)
		_wreck = prop("wreck", at + Vector2i(1, 0), Lang.t("Destroços"), Lang.t("Examinar"))
		_wreck.used.connect(_examine)
		prop("crate", at + Vector2i(2, 1))
		prop("satchel", at + Vector2i(0, 1))
		block([at + Vector2i(1, 0)])
		var kind: String = HUMANS[biome] if randf() < 0.6 else BEASTS[biome]
		for c in director.ring(at + Vector2i(1, 1), 2 if level < 8 else 3, 2, 4):
			mob(kind, c)
		phase = "guarded"
		return true

	func _examine(_index: int) -> void:
		if phase == "guarded":
			toast(text("busy"))
		elif not people.is_empty():
			talk(people[0])

	func tick(_delta: float) -> void:
		if phase == "guarded" and alive().is_empty():
			phase = "clear"
			age = 0.0
			var hide := director.ring(Grid.world_to_cell(_wreck.global_position), 1, 5, 7)[0]
			var owner := actor("owner", Lang.t("Dono da caravana"), "inn_trader_" + style, hide)
			owner.walk_to(Grid.world_to_cell(_wreck.global_position) + Vector2i(-1, 1))
			owner.say(text("clear"))

	func page(_role: String) -> Dictionary:
		match phase:
			"give", "half":
				return {"lines": [text(phase), text("thanks")] if phase == "give" else [text(phase)], "choices": [LEAVE]}
		return {"lines": [text("greet")], "choices": [
			say(Lang.t("A carga é sua. Só quis ajudar."), "give"),
			say(Lang.t("Metade da carga pelo resgate."), "half")]}

	func choose(_role: String, arg: String) -> bool:
		phase = arg
		_wreck.settle()
		if arg == "give":
			reward(coin(2.0), 2.0)
		else:
			reward(coin(4.0))
		return true

	func closed() -> void:
		if phase in ["give", "half"]:
			leave()

## Carroça parada na beira da estrada, com o estoque do dia do viajante.
class Merchant extends Base:
	const SHEET := preload("res://assets/tiles/vehicles.png")
	const SPOTS := {"bastiao": 0, "altarrubra": 1, "porto_bruma": 2, "solmorto": 3, "fortefrio": 4}

	func start() -> bool:
		var road := director.far_street()
		if road == Vector2i.MAX:
			return false
		var at := director.roadside(road, 3)
		if at == Vector2i.MAX:
			return false
		_settle(at)
		patience = 240.0
		var cart := Sprite2D.new()
		cart.texture = SHEET
		cart.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		cart.region_enabled = true
		var index: int = SPOTS[style]
		cart.region_rect = Rect2(index % 4 * 208, index / 4 * 176, 208, 176)
		cart.centered = false
		cart.offset = Vector2(-112, -166)
		cart.position = Grid.cell_to_world(at + Vector2i(1, 0)) + Vector2(0, 15)
		director.add_child(cart)
		props.append(cart)
		block([at, at + Vector2i(1, 0), at + Vector2i(2, 0)])
		actor("merchant", info.name, "inn_trader_" + style, at + Vector2i(1, 1))
		return true

	func tick(_delta: float) -> void:
		if phase.is_empty() and met:
			phase = "seen"
			people[0].say(text("hail"))

	func page(_role: String) -> Dictionary:
		var bye := {"label": Lang.t("Boa viagem."), "action": "close"}
		if phase == "news":
			return {"lines": [text("news")], "choices": [bye]}
		return {"lines": [text("greet")], "choices": [
			{"label": Lang.t("Ver mercadorias."), "action": "open_shop", "shop_id": Inn.TRADER_PREFIX + "estrada"},
			say(Lang.t("Que notícias traz?"), "news"), bye]}

	func choose(_role: String, arg: String) -> bool:
		phase = arg
		return true

	func closed() -> void:
		phase = "seen"

## Alguém caído pede uma poção. Às vezes é isca, e quem repara nas botas sai
## no lucro.
class Wounded extends Base:
	const TRAP_CHANCE := 0.3
	var trap := false

	func start() -> bool:
		var road := director.far_street()
		if road == Vector2i.MAX:
			return false
		var at := director.roadside(road)
		if at == Vector2i.MAX:
			return false
		_settle(at)
		trap = player().stats.level >= 6 and player().stats.level + 6 >= level and randf() < TRAP_CHANCE
		var a := actor("wounded", info.name, "folk_runner_" + style, at)
		a.get_node("Visual").rotation = PI / 2.0
		a.get_node("Visual").position = Vector2(-4, 4)
		return true

	func tick(_delta: float) -> void:
		if phase.is_empty() and met:
			phase = "seen"
			people[0].say(text("hail"))
		elif phase == "fight" and alive().is_empty():
			reward(0, 1.0)
			over = true

	func page(_role: String) -> Dictionary:
		if phase in ["healed", "no_potion", "unmasked"]:
			return {"lines": [text(phase)], "choices": [LEAVE]}
		var lines: Array = [text("trap" if trap else "greet")]
		var choices: Array = []
		if trap:
			lines.append(text("clue"))
			choices.append(say(Lang.t("Suas botas estão limpas demais."), "unmask"))
		var item := potion()
		if not item.is_empty():
			choices.append(say(Lang.t("Dar uma %s.") % String(ItemDB.get_item(item).name).to_lower(), "heal"))
		choices.append(say(Lang.t("Não tenho como ajudar."), "refuse"))
		return {"lines": lines, "choices": choices}

	func choose(_role: String, arg: String) -> bool:
		match arg:
			"unmask":
				phase = "unmasked"
				_stand()
				reward(coin(1.2), 1.0)
			"heal":
				if trap:
					_spring()
					return false
				if not inventory().remove_item(potion(), 1):
					return true
				phase = "healed"
				_stand()
				reward(coin(1.6), 1.6)
			"refuse":
				if trap:
					_spring()
					return false
				phase = "no_potion"
		return true

	func _stand() -> void:
		var visual := people[0].get_node("Visual") as Node2D
		visual.rotation = 0.0
		visual.position = Vector2.ZERO

	func closed() -> void:
		if phase in ["healed", "unmasked"]:
			leave()
		elif phase == "no_potion":
			phase = "seen"

	func _spring() -> void:
		phase = "fight"
		toast(text("sprung"))
		people[0].queue_free()
		people.clear()
		mob(HUMANS[biome], cell, Lang.t("Falso ferido"))
		for c in director.ring(cell, 1 if player().stats.level < 12 else 2, 4, 6):
			hunt(mob(HUMANS[biome], c, Lang.t("Emboscador")))

## Romeiros em fila. Esmola vale uma bênção.
class Pilgrims extends Base:
	func start() -> bool:
		var from := director.far_street()
		if from == Vector2i.MAX:
			return false
		_settle(from)
		var path := Grid.find_path(from, Grid.cell_of(player()), null, true)
		if path.size() < 8:
			return false
		var beyond := path.duplicate()
		beyond.append_array(director.way_out(path[-1]).slice(1))
		for i in 3:
			var at := mini(2 * (2 - i), path.size() - 1)
			var a := actor("pilgrim", Lang.t("Peregrino"), ["market_pocoes_", "folk_grower_", "folk_baker_"][i] + style, path[at])
			a.speed = 40.0
			a.walk(beyond.slice(at + 1, beyond.size() - 2 * i))
		return true

	func tick(_delta: float) -> void:
		if phase.is_empty() and distance_to(people[0]) <= 7:
			phase = "seen"
			people[0].say(text("hail"))
		if people.all(func(p: RoadActor) -> bool: return not p.busy()):
			leave()

	func page(_role: String) -> Dictionary:
		if phase in ["alms", "bye"]:
			return {"lines": [text(phase)], "choices": [LEAVE]}
		var choices: Array = [say(Lang.t("Hoje não."), "bye")]
		if inventory().gold >= coin(0.6):
			choices.push_front(say(Lang.t("Dar %d de ouro.") % coin(0.6), "alms"))
		return {"lines": [text("greet")], "choices": choices}

	func choose(_role: String, arg: String) -> bool:
		if arg == "alms":
			if not pay(coin(0.6)):
				return true
			player().stats.clear_negative_effects()
			player().stats.restore_full()
			VFX.spawn("heal_pulse", player().global_position, {"radius": 48.0})
			reward(0, 1.0)
			people[0].say(text("alms"))
		phase = arg
		return true

	func closed() -> void:
		if phase == "bye":
			phase = "seen"

## Dois guardas contra bandidos no meio da estrada.
class Skirmish extends Base:
	var helped := false

	func start() -> bool:
		var at := director.far_street(false, 14, 20)
		if at == Vector2i.MAX:
			return false
		_settle(at)
		var spots := director.ring(at, 5, 0, 3)
		for i in 2:
			ally("guard", Lang.t("Guarda"), "folk_watch_" + style, spots[i], 1.3)
		for i in 2 if level < 8 else 3:
			mob(HUMANS[biome], spots[2 + i])
		phase = "fight"
		return true

	func killed(enemy: Node) -> void:
		helped = helped or distance_to(enemy) <= 8

	func tick(_delta: float) -> void:
		if phase == "fight":
			if met and not people.is_empty() and not people[0].has_meta("hailed"):
				people[0].set_meta("hailed", true)
				people[0].say(text("hail"))
			if alive().is_empty():
				phase = "won"
				age = 0.0
				if not people.is_empty():
					people[0].say(Lang.t("Ei! Você aí!") if helped else Lang.t("Acabou..."))
			elif people.is_empty():
				phase = "fallen"
				toast(text("fallen"))
		if phase in ["won", "fallen"] and people.is_empty() and alive().is_empty():
			over = true
		elif phase == "won" and age > 45.0:
			leave()

	func page(_role: String) -> Dictionary:
		if phase == "won" and helped:
			phase = "paid"
			reward(coin(2.0), 1.6)
			return {"lines": [text("greet_helped")], "choices": [{"label": Lang.t("Foi um prazer."), "action": "close"}]}
		return {"lines": [text("greet")], "choices": [LEAVE]}

	func closed() -> void:
		if phase != "fight":
			leave()

## Um viajante corre na direção do jogador com feras no encalço.
class Chase extends Base:
	func start() -> bool:
		var from := director.far_street()
		if from == Vector2i.MAX:
			return false
		_settle(from)
		var path := Grid.find_path(from, Grid.cell_of(player()), null, true)
		if path.size() < 8:
			return false
		var a := ally("runner", info.name, "folk_runner_" + style, path[5], 1.4)
		a.fights = false
		a.move_speed = 112.0
		a.route = every(path.slice(5), 3)
		for c in director.ring(from, 2, 0, 2):
			var e := mob(BEASTS[biome], c)
			hunt(e)
		phase = "run"
		return true

	func tick(_delta: float) -> void:
		if people.is_empty():
			if phase == "run":
				phase = "lost"
				toast(text("lost"))
			if alive().is_empty():
				over = true
			return
		var a: RoadAlly = people[0]
		if phase == "run":
			if met and not a.has_meta("hailed"):
				a.set_meta("hailed", true)
				a.say(text("hail"))
			if a.route.is_empty():
				a.follows = true
			if alive().is_empty():
				phase = "safe"
				age = 0.0
				a.follows = false
				a.stop()
				a.say(Lang.t("Acabou? Acabou mesmo?"))
		elif phase == "safe" and age > 45.0:
			leave()

	func page(_role: String) -> Dictionary:
		if phase == "safe":
			phase = "paid"
			reward(coin(1.8), 1.6)
			return {"lines": [text("greet")], "choices": [{"label": Lang.t("Fique na estrada."), "action": "close"}]}
		return {"lines": [text("hail")], "choices": [LEAVE]}

	func closed() -> void:
		if phase == "paid":
			leave()

## Barreira falsa no meio da estrada. Quem é da corte reconhece o golpe.
class Toll extends Base:
	var _toll := 0
	var _met_at := Vector2i.MAX

	func start() -> bool:
		var at := director.far_street()
		if at == Vector2i.MAX:
			return false
		_settle(at)
		var spots := director.ring(at, 3, 1, 2)
		prop("banner", spots[0])
		actor("collector", Lang.t("Cobrador da coroa"), "merchant" if style == "bastiao" else "market_banco_" + style, at)
		for i in 2:
			actor("thug", Lang.t("Fiscal"), "folk_watch_" + style, spots[i + 1])
		phase = "waiting"
		return true

	func tick(_delta: float) -> void:
		var lead: Node2D = people[0] if not people.is_empty() else null
		if phase == "waiting" and lead:
			if met and not lead.has_meta("hailed"):
				lead.set_meta("hailed", true)
				lead.say(text("hail"))
			if distance_to(lead) <= 2 and can_stop_player():
				talk(lead)
		elif phase == "fight" and alive().is_empty():
			toast(text("won"))
			reward(coin(1.6), 1.0)
			over = true

	func page(_role: String) -> Dictionary:
		match phase:
			"paid", "unmasked":
				return {"lines": [text(phase)], "choices": [LEAVE]}
			"bluff":
				return {"lines": [text("seal"), text("bluff")], "choices": _choices(false)}
		_toll = mini(inventory().gold, coin(1.0))
		var greet := "greet_regencia" if town.id == "altarrubra" and not Story.has_queen() else "greet"
		return {"lines": [text(greet, {"gold": coin(1.0), "place": town.name})], "choices": _choices(true)}

	func _choices(ask: bool) -> Array:
		var out: Array = []
		if _toll > 0:
			out.append(say(Lang.t("Pagar %d de ouro.") % _toll, "pay"))
		if ask:
			out.append(say(Lang.t("Mostre o selo da corte."), "seal"))
		out.append(say(Lang.t("Não pago imposto a ladrão."), "fight"))
		return out

	func choose(_role: String, arg: String) -> bool:
		match arg:
			"pay":
				if pay(_toll):
					phase = "paid"
			"seal":
				if court_rank() >= 1 or player().stats.level >= level + 8:
					phase = "unmasked"
					reward(coin(1.6), 1.0)
				else:
					phase = "bluff"
			"fight":
				_attack()
				return false
		return true

	func closed() -> void:
		if phase in ["paid", "unmasked"]:
			leave()
		elif phase in ["waiting", "bluff"]:
			# Virou as costas: eles gritam, mas não saem do posto.
			phase = "ignored"
			people[0].say(Lang.t("Ei! A coroa vai saber disso!"))

	func _attack() -> void:
		phase = "fight"
		toast(text("fight"))
		var spots: Array = people.slice(1).map(func(p: RoadActor) -> Vector2i: return p.get_cell())
		for p: RoadActor in people.slice(1):
			p.queue_free()
		var lead: RoadActor = people[0]
		lead.talks = false
		lead.speed = 120.0
		lead.say(Lang.t("Eu não brigo, eu administro!"))
		lead.walk(director.way_out(lead.get_cell()))
		lead.arrived.connect(lead.vanish)
		people = [lead]
		for at: Vector2i in spots:
			hunt(mob(HUMANS[biome], at, Lang.t("Falso fiscal")))

## Caçador pede ajuda para pegar um procurado que acampa ali perto.
class Hunter extends Base:
	const LIMIT := 200.0
	var prey: Node2D
	var _name := ""
	var _hunter: RoadAlly
	var _time := 0.0

	func start() -> bool:
		var at := director.far_street()
		if at == Vector2i.MAX:
			return false
		_settle(at)
		_name = info.names.pick_random()
		_hunter = ally("hunter", info.name, "market_couro_" + style, at, 1.5)
		phase = "offer"
		return true

	func tick(delta: float) -> void:
		if phase == "offer" and met and not _hunter.has_meta("hailed"):
			_hunter.set_meta("hailed", true)
			_hunter.say(text("hail"))
		if phase == "hunt":
			_time += delta
			if not is_instance_valid(prey) or prey._dying:
				phase = "won"
				age = 0.0
				if is_instance_valid(_hunter) and _hunter.is_alive():
					_hunter.follows = false
					_hunter.say(Lang.t("Nove dias!"))
				else:
					reward(coin(3.0), 2.4)
					leave()
			elif _time > LIMIT:
				toast(text("lost"))
				leave()
		elif phase == "won" and age > 60.0:
			leave()

	func page(_role: String) -> Dictionary:
		match phase:
			"go", "hunt":
				return {"lines": [text("go")], "choices": [{"label": Lang.t("Vamos."), "action": "close"}]}
			"no":
				return {"lines": [text("no")], "choices": [LEAVE]}
			"won", "paid":
				if phase == "won":
					phase = "paid"
					reward(coin(3.0), 2.4)
				return {"lines": [text("won")], "choices": [{"label": Lang.t("Boa caçada."), "action": "close"}]}
		return {"lines": [text("greet", {"name": _name})], "choices": [say(Lang.t("Meio a meio."), "go"), say(Lang.t("Não é minha briga."), "no")]}

	func choose(_role: String, arg: String) -> bool:
		phase = arg
		return true

	func closed() -> void:
		match phase:
			"go":
				phase = "hunt"
				_hunter.follows = true
				var camp := director.far_street(false, 14, 26)
				if camp == Vector2i.MAX:
					camp = director.ring(Grid.cell_of(player()), 1, 12, 16)[0]
				prop("campfire", director.ring(camp, 1, 1, 3)[0]).settle()
				prey = mob(HUMANS[biome], camp, _name.substr(0, 1).to_upper() + _name.substr(1), 2.0)
				mob(HUMANS[biome], camp + Vector2i.RIGHT, Lang.t("Capanga"))
				toast(text("seen", {"name": _name.substr(0, 1).to_upper() + _name.substr(1)}))
			"no", "paid":
				leave()

## Fogo-fátuo: três saltos para fora da estrada, até um tesouro ou uma cova.
class Lights extends Base:
	const HOPS := 3
	const TRAP_CHANCE := 0.35
	var trap := false
	var light: Node2D
	var _hop := 0

	func start() -> bool:
		var road := director.far_street(false, 13, 20)
		if road == Vector2i.MAX:
			return false
		_settle(road)
		trap = player().stats.level >= 4 and player().stats.level + 6 >= level and randf() < TRAP_CHANCE
		light = Wisp.new()
		light.position = Grid.cell_to_world(road)
		director.add_child(light)
		props.append(light)
		phase = "lead"
		return true

	func tick(_delta: float) -> void:
		if phase == "lead":
			if distance_to(light) <= 3 and not light.moving:
				_next()
		elif phase == "fight" and alive().is_empty():
			phase = "chest"
			_bury()

	func _next() -> void:
		_hop += 1
		if _hop > HOPS:
			light.fade()
			if trap:
				phase = "fight"
				toast(text("trap"))
				for c in director.ring(Grid.world_to_cell(light.global_position), 2, 1, 3):
					hunt(mob(UNDEAD[biome], c))
			else:
				phase = "chest"
				_bury()
			return
		var here := Grid.world_to_cell(light.global_position)
		var best := here
		var score := -INF
		for c in director.ring(here, 24, 6, 9):
			var region := WorldRegions.region_at("overworld", c)
			if WorldRegions.is_safe(region) or not director.open_road(region):
				continue
			# Para longe da estrada e do jogador.
			var value := Vector2(c - Grid.cell_of(player())).length() - (6.0 if director.near_street(c, 2) != Vector2i.MAX else 0.0)
			if value > score:
				score = value
				best = c
		light.go(Grid.cell_to_world(best))

	func _bury() -> void:
		toast(text("found"))
		age = 0.0
		var chest := prop("satchel", Grid.world_to_cell(light.global_position), Lang.t("Terra remexida"), Lang.t("Desenterrar"))
		chest.used.connect(_dig.bind(chest))

	func _dig(_index: int, chest: QuestPoint) -> void:
		if phase != "chest":
			return
		phase = "done"
		chest.settle()
		reward(coin(3.0 if trap else 2.2), 1.0)
		if inventory().add_item(POTIONS[0 if level < 15 else 1], 1) == 0:
			toast(Lang.t("Havia uma poção junto."))
		leave()

# ==================================================================== cidade

## Esbarra no jogador, leva parte do ouro e corre. Alcançado, devolve.
class Pickpocket extends Base:
	const REACHED := 1
	var _loot := 0
	var _repath := 0.0
	var _time := 0.0

	func start() -> bool:
		if inventory().gold < 40:
			return false
		var from := director.far_street(true)
		if from == Vector2i.MAX:
			return false
		_settle(from)
		var a := actor("thief", Lang.t("Passante"), "folk_runner_" + style, from)
		a.talks = false
		a.speed = 74.0
		phase = "coming"
		return true

	func tick(delta: float) -> void:
		var a: RoadActor = people[0]
		_time += delta
		if phase == "coming":
			if _time > 40.0 or director.place_kind() != "city":
				leave()
				return
			_repath -= delta
			if _repath <= 0.0:
				_repath = 0.75
				a.walk_to(Grid.cell_of(player()))
			if distance_to(a) <= REACHED and can_stop_player():
				_steal(a)
		elif phase == "run":
			if distance_to(a) <= REACHED and _time > 2.0:
				_catch(a)
			elif not a.busy() or distance_to(a) > 18:
				phase = "lost"
				toast(text("lost", {"gold": _loot}))
				a.vanish()
				leave()

	func _steal(a: RoadActor) -> void:
		var purse := inventory().gold
		_loot = mini(purse, clampi(roundi(purse * 0.05), 10, coin(2.0)))
		pay(_loot)
		phase = "run"
		_time = 0.0
		a.say(text("hail"))
		toast(text("cue", {"gold": _loot}))
		# Mais lento que o jogador: dá para alcançar, mas não parado.
		a.speed = 106.0
		a.hurried = true
		var far := director.streets(46)
		var goal := a.get_cell()
		var score := -INF
		for c: Vector2i in far:
			var value: float = far[c] + Vector2(c - a.get_cell()).length() * 0.5
			if value > score and WorldRegions.is_safe(WorldRegions.region_at("overworld", c)):
				score = value
				goal = c
		a.walk_to(goal)

	func _catch(a: RoadActor) -> void:
		phase = "caught"
		a.stop()
		a.say(text("caught"))
		inventory().add_item("gold_coin", _loot)
		reward(coin(0.6), 0.8)
		toast(text("back", {"gold": _loot}))
		leave()

## Base dos que ficam parados numa rua larga, com uma plateia.
class Street extends Base:
	func stand(role: String, title: String, look: String, crowd := 2) -> bool:
		var at := _wide()
		if at == Vector2i.MAX:
			return false
		_settle(at)
		patience = 200.0
		actor(role, title, look, at)
		var spots := director.ring(at, crowd, 2, 2)
		for i in crowd:
			var who := actor("crowd", Lang.t("Morador"), ["folk_grower_", "folk_runner_", "folk_baker_"][randi() % 3] + style, spots[i])
			who.talks = false
		return true

	## Rua com espaço em volta, longe de balcões, portas e moradores.
	func _wide() -> Vector2i:
		var people_near: Array = player().get_tree().get_nodes_in_group("npc").map(func(n: Node2D) -> Vector2i: return Grid.world_to_cell(n.global_position))
		for i in 30:
			var c := director.far_street(true, 10, 26)
			if c == Vector2i.MAX:
				return c
			var free := not people_near.any(func(o: Vector2i) -> bool: return Grid.cell_distance(o, c) <= 2)
			for y in range(-1, 2):
				for x in range(-1, 2):
					free = free and director.street(c + Vector2i(x, y))
			if free:
				return c
		return Vector2i.MAX

	func tick(_delta: float) -> void:
		if phase.is_empty() and met:
			phase = "seen"
			people[0].say(text("hail", {"place": town.name}))
		elif met and fmod(age, 14.0) < 0.25 and distance_to(people[0]) <= SEEN and not leaving:
			people[0].say(text("hail", {"place": town.name}))

	func closed() -> void:
		phase = "seen"

## Lê as notícias: o quadro da guilda, quem procura ajuda e os feitos.
class Herald extends Street:
	func start() -> bool:
		return stand("herald", info.name, "folk_runner_" + style)

	func page(_role: String) -> Dictionary:
		var lines: Array = [text("greet")]
		var board: Array = Contracts.offers(town.id).map(func(o: Dictionary) -> String: return Contracts.build(town.id, o).name)
		lines.append(text("contracts", {"name": "; ".join(board)}))
		var open: Array = QuestDB.all_ids().filter(func(q: String) -> bool: return QuestLog.is_available(q) and _from_here(q))
		if not open.is_empty():
			open.sort()
			# A mesma notícia o dia todo.
			var pick: String = open[GameClock.day() % open.size()]
			var giver := _npc(QuestDB.get_quest(pick).giver_npc_id)
			lines.append(text("quest", {"name": giver.npc_name, "quest": QuestDB.get_quest(pick).name}))
		var fallen: Array = WorldManager.bosses_defeated.keys()
		if fallen.is_empty():
			lines.append(text("star"))
		else:
			lines.append(text("boss", {"name": MobDB.get_mob(fallen[GameClock.day() % fallen.size()]).name}))
		var talk := tellings("talk")
		lines.append(talk[GameClock.day() % talk.size()])
		return {"lines": lines, "choices": [{"label": Lang.t("Obrigado pelas notícias."), "action": "close"}]}

	func _from_here(quest: String) -> bool:
		var npc := _npc(String(QuestDB.get_quest(quest).get("giver_npc_id", "")))
		return npc != null and director.town_of(Grid.world_to_cell(npc.global_position)).id == town.id

	func _npc(npc_id: String) -> NPC:
		for n: Node in player().get_tree().get_nodes_in_group("npc"):
			if n.npc_id == npc_id:
				return n
		return null

## Toca na rua; por uma moeda, canta os feitos do jogador.
class Musician extends Street:
	var _paid := false

	func start() -> bool:
		if not stand("musician", info.name, "folk_grower_" + style, 3):
			return false
		var notes := preload("res://scripts/world/road_notes.gd").new()
		people[0].add_child(notes)
		return true

	func page(_role: String) -> Dictionary:
		if phase == "song":
			var fallen: Array = WorldManager.bosses_defeated.keys()
			var song := text("young") if fallen.is_empty() else text("ballad", {"name": MobDB.get_mob(fallen.pick_random()).name})
			return {"lines": [song, text("after")], "choices": [{"label": "Bravo!", "action": "close"}]}
		var choices: Array = [say(Lang.t("Só vim escutar."), "bye")]
		if not _paid and inventory().gold >= coin(0.4):
			choices.push_front(say(Lang.t("Pagar %d de ouro pela canção.") % coin(0.4), "song"))
		return {"lines": [text("bye" if phase == "bye" else "greet")], "choices": choices if phase != "bye" else [LEAVE]}

	func choose(_role: String, arg: String) -> bool:
		if arg == "song":
			if not pay(coin(0.4)):
				return true
			_paid = true
			player().stats.restore_full()
			reward(0, 0.6)
		phase = arg
		return true

## Dois dados de verdade: abaixo e acima de sete pagam o dobro, sete paga cinco.
class Dice extends Street:
	const ROUNDS := 4
	var rounds := 0
	var last := Vector2i.ZERO
	var _bet := 0

	func start() -> bool:
		if not stand("dice", Lang.t("Dono dos dados"), "market_banco_" + style if style != "bastiao" else "merchant"):
			return false
		_bet = coin(0.8)
		return true

	func page(_role: String) -> Dictionary:
		var bye := {"label": Lang.t("Guardar as moedas."), "action": "close"}
		var lines: Array = []
		if phase in ["win", "lose"]:
			lines.append(text(phase, {"name": Lang.t("%d e %d") % [last.x, last.y]}))
		if rounds >= ROUNDS:
			return {"lines": lines + [text("enough")], "choices": [bye]}
		lines.append(text("greet", {"gold": _bet}))
		lines.append(Lang.t("Você tem %d de ouro.") % inventory().gold)
		if inventory().gold < _bet:
			return {"lines": lines, "choices": [bye]}
		return {"lines": lines, "choices": [say(Lang.t("Menos de sete."), "low"), say(Lang.t("Mais de sete."), "high"), say(Lang.t("Sete cravado."), "seven"), bye]}

	func choose(_role: String, arg: String) -> bool:
		if rounds >= ROUNDS or not pay(_bet):
			return true
		rounds += 1
		last = Vector2i(randi_range(1, 6), randi_range(1, 6))
		var total := last.x + last.y
		var won := {"low": total < 7, "high": total > 7, "seven": total == 7}[arg] as bool
		phase = "win" if won else "lose"
		if won:
			inventory().add_item("gold_coin", _bet * (5 if arg == "seven" else 2))
		return true

## Um pão, um moleque e uma padeira furiosa.
class Dispute extends Street:
	func start() -> bool:
		if not stand("baker", Lang.t("Padeira"), "folk_baker_" + style, 1):
			return false
		var boy: RoadActor = people[1]
		boy.queue_free()
		people.remove_at(1)
		var lad := actor("boy", Lang.t("Menino"), "folk_runner_" + style, cell + Vector2i.RIGHT)
		lad.get_node("Visual").scale = Vector2(0.75, 0.75)
		lad.get_node("Visual").position = Vector2(0, 3)
		return true

	func tick(delta: float) -> void:
		if phase.is_empty() or phase == "seen":
			super(delta)

	func page(role: String) -> Dictionary:
		if role == "boy":
			return {"lines": [text("boy_free" if phase in ["paid", "mediate"] else "boy")], "choices": [LEAVE]}
		if phase in ["paid", "mediate", "guard"]:
			return {"lines": [text(phase)], "choices": [LEAVE]}
		var price := coin(0.3)
		var choices: Array = []
		if inventory().gold >= price:
			choices.append(say(Lang.t("Eu pago o pão. %d de ouro.") % price, "paid"))
		if court_rank() >= 1:
			choices.append(say(Lang.t("Dou minha palavra por ele."), "mediate"))
		choices.append(say(Lang.t("Chame a guarda."), "guard"))
		return {"lines": [text("greet", {"gold": price})], "choices": choices}

	func choose(_role: String, arg: String) -> bool:
		if arg == "paid":
			if not pay(coin(0.3)):
				return true
			reward(0, 1.2)
		elif arg == "mediate":
			reward(0, 1.2)
		phase = arg
		return true

	func closed() -> void:
		if phase in ["paid", "mediate", "guard"]:
			leave()
