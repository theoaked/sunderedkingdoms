extends "res://tools/check_quest_content.gd"
## Encontros ao acaso (scripts/world/road_events.gd): força cada tipo do
## começo ao fim, com os desfechos de pagar, lutar e ignorar, o ritmo, os
## biomas, salvar no meio e a limpeza.
## Godot --headless --path . --script res://tools/check_road_events.gd -- --save-path=<pasta temporária>/ [--shots=<pasta>] [--only=<tipo>]

## Carregado depois dos autoloads (ver _hero).
var Events: GDScript
const ROADS := {"forest": "bastiao", "plains": "altarrubra", "desert": "solmorto", "snow": "fortefrio"}
var spots := {}
var dir: Node
var inv: Node
var stats: Node
var places := {}
var slowest := 0.0
var slowest_kind := ""

func _files() -> Array:
	return []

func _check_data(_ids: Array) -> void:
	pass

func _in_order(_ids: Array) -> Array:
	return ["contratos"]

func _hero() -> void:
	Events = load("res://scripts/world/road_events.gd")
	player = current_scene.get_node("Player")
	panel = current_scene.get_node("DialoguePanel")
	dir = current_scene.get_node("World/RoadEvents")
	inv = player.get_node("Inventory")
	stats = player.get_node("Stats")

func _play(_id: String) -> void:
	_hero()
	_expect(not Events.enabled, "o acaso fica desligado nos testes por script")
	# Só os inimigos dos encontros interessam aqui.
	for n in current_scene.get_node("World").find_children("*", "", true, false):
		if n.has_method("respawn_key"):
			n.queue_free()
	await _wait_frames(3)
	_free_mobs()
	_find_spots()
	stats.level = 30
	var kinds: Array = Events.data().keys()
	for kind: String in kinds:
		if only.is_empty() or kind.contains(only):
			_expect(has_method("_ev_" + kind), "%s sem roteiro de teste" % kind)
			await call("_ev_" + kind)
	_tellings()
	if only.is_empty():
		await _biomes()
		await _rhythm()
		await _riding()
		await _ignore()
		await _saving()
	print("começo mais lento: %.1f ms (%s)" % [slowest, slowest_kind])

## Falas de lista com condição: citam missões que existem, sobra sempre uma sem
## condição, e a notícia de Altarrubra muda com a coroa.
func _tellings() -> void:
	var story := root.get_node("Story")
	for kind: String in Events.data():
		var texts: Dictionary = Events.data()[kind].get("text", {})
		for key: String in texts:
			if texts[key] is Array:
				_expect(texts[key].any(func(l: Variant) -> bool: return l is String), "%s/%s: sem fala livre" % [kind, key])
				for l: Variant in texts[key]:
					for id: String in (story.quests_in(l.when) if l is Dictionary else []):
						_expect(db.has_quest(id), "%s/%s cita a missão %s" % [kind, key, id])
	var news: RefCounted = load("res://scripts/world/road_event.gd").new()
	news.info = Events.data().merchant
	var regency: Array = news.tellings("news")
	story.legacy_crown = true
	var queen: Array = news.tellings("news")
	story.legacy_crown = false
	_expect(regency.size() == queen.size() and regency.back() != queen.back() and queen.back().contains("tem rainha"), "notícia muda com a coroa")

func _free_mobs() -> void:
	for e in get_nodes_in_group("enemy"):
		grid.release_all(e)
		e.free()

func _find_spots() -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world_layout.json"))
	for p: Dictionary in layout.settlements:
		places[p.id] = Vector2i(p.cell[0], p.cell[1])
	var regions := root.get_node("WorldRegions")
	dir.player = player
	for biome: String in ROADS:
		spots[biome] = []
		# Trechos de estrada em volta da cidade, com rua fora da tela.
		var home: Vector2i = places[ROADS[biome]]
		for r in range(24, 110, 4):
			for i in r / 2:
				var c := home + Vector2i(Vector2.from_angle(TAU * i / (r / 2)) * r)
				if spots[biome].size() >= 6 or not dir.street(c) or not dir.open_road(regions.region_at("overworld", c)) \
						or regions.is_safe(regions.region_at("overworld", c)) \
						or spots[biome].any(func(o: Vector2i) -> bool: return Vector2(o - c).length() < 14.0):
					continue
				player.global_position = grid.cell_to_world(c)
				if dir.streets().size() > 50 and dir.far_street() != Vector2i.MAX:
					spots[biome].append(c)
		_expect(spots[biome].size() > 2, "%s: há estrada aberta (%s)" % [biome, spots[biome]])

## Põe o jogador no lugar e começa o encontro.
func _start(kind: String, biome := "plains", city := "altarrubra") -> Object:
	await _close()
	dir.clear()
	_free_mobs()
	for c in get_nodes_in_group("corpse"):
		c.queue_free()
	var tries: Array = spots[biome] if Events.data()[kind].place == "road" else [places[city], places[city] + Vector2i(0, 8), places[city] + Vector2i(0, -8)]
	for i in 12:
		await _goto(tries[i % tries.size()])
		dir._calm = 99.0
		var t := Time.get_ticks_usec()
		var began: bool = dir.start(kind)
		var took := (Time.get_ticks_usec() - t) / 1000.0
		if took > slowest:
			slowest = took
			slowest_kind = "%s em %s" % [kind, biome]
		if began:
			break
	if not _expect(dir.current != null, "%s: começa (%s)" % [kind, biome]):
		return null
	return dir.current

## Leva o jogador até alguém do encontro e abre a conversa.
func _meet(e: Object, index := 0) -> bool:
	if e.people.size() <= index:
		return _expect(false, "%s: ninguém para conversar" % e.id)
	var who: Node2D = e.people[index]
	await _goto(grid.world_to_cell(who.global_position) + Vector2i(1, 0))
	await create_timer(0.3).timeout
	if not panel.visible and is_instance_valid(who):
		_expect(who.can_interact(player), "%s: aceita conversa" % e.id)
		who.interact(player)
	await process_frame
	return _expect(panel.visible, "%s: conversa abre" % e.id)

func _shut() -> void:
	panel._close()
	await _wait_frames(2)

func _press_ok(e: Object, part: String) -> void:
	_expect(await _press(part), "%s: opção '%s' (%s)" % [e.id, part, _labels()])

func _kill(e: Object) -> void:
	_slay(e.mobs)
	await _wait_until(func() -> bool: return e.alive().is_empty())

## O encontro acaba sozinho e não deixa nada para trás.
func _ends(e: Object, what := "") -> void:
	# O jogador segue viagem.
	_expect(await _wait_until(func() -> bool: return dir.current == null, 60.0), "%s %s: termina (%s)" % [e.id, what, e.phase])
	dir.clear()
	await _clean(e.id)

func _clean(what: String) -> void:
	await create_timer(0.8).timeout
	_expect(dir.get_child_count() == 1, "%s: sobrou %s" % [what, dir.get_children()])
	_expect(get_nodes_in_group("enemy").is_empty(), "%s: sobrou inimigo" % what)
	_expect(get_nodes_in_group("ally").is_empty(), "%s: sobrou aliado" % what)

func _shot_near(e: Object, file: String) -> void:
	if shots.is_empty():
		return
	Engine.time_scale = 1.0
	if not e.people.is_empty():
		await _goto(grid.world_to_cell(e.people[0].global_position) + Vector2i(-2, 1))
	await create_timer(1.2).timeout
	await _shot(file)
	Engine.time_scale = 6.0

# ------------------------------------------------------------------ estrada

func _ev_patrol() -> void:
	log_.deserialize({})
	var e: Object = await _start("patrol")
	_expect(e.people.size() == 3, "patrulha: três soldados")
	_expect(await _wait_until(func() -> bool: return e.met, 20.0), "patrulha: chega até o jogador")
	await _shot_near(e, "patrulha")
	await _meet(e)
	await _press_ok(e, "Como está a estrada")
	_expect(panel.lines_label.text.contains("nível"), "patrulha: fala do perigo")
	await _shut()
	await _meet(e)
	await _press_ok(e, "acompanhar")
	_expect(e.phase == "asked", "patrulha: recusa desconhecido")
	await _shut()
	_mark_done("court_%s_1" % e.town.id)
	await _meet(e)
	await _press_ok(e, "acompanhar")
	await _shut()
	_expect(e.phase == "with" and e.people[0].follows, "patrulha: acompanha quem a corte conhece")
	var foe: Node2D = e.mob("plains_goblin", grid.cell_of(player) + Vector2i(3, 0))
	_expect(await _wait_until(func() -> bool: return not is_instance_valid(foe) or foe._dying, 40.0), "patrulha: soldados lutam")
	e._with = 89.0
	await _ends(e)

func _ev_robbers() -> void:
	# Pagar.
	inv.gold = 1000
	stats.level = 20
	var e: Object = await _start("robbers")
	_expect(await _wait_until(func() -> bool: return panel.visible, 30.0), "assalto: abordam sozinhos")
	await _shot("assalto_conversa")
	var toll: int = e._toll
	_expect(toll >= e.coin(1.2) and toll <= e.coin(4.0), "assalto: preço dentro do teto (%d)" % toll)
	await _press_ok(e, "Pagar %d" % toll)
	_expect(inv.gold == 1000 - toll, "assalto: cobra o combinado")
	await _press_ok(e, "Seguir")
	await _ends(e, "pago")
	_expect(inv.gold == 1000 - toll, "assalto: nada além do pago")
	# Virar as costas para a conversa é recusar.
	e = await _start("robbers")
	await _wait_until(func() -> bool: return panel.visible, 30.0)
	await _shut()
	await _wait_frames(2)
	_expect(e.phase == "fight" and e.alive().size() == 3 and e.people.is_empty(), "assalto: fechar vira luta (%s)" % e.phase)
	await create_timer(0.6).timeout
	await _shot("assalto_luta")
	for m in e.alive():
		_expect(m.rank != "boss" and m.level == e.level, "assalto: nível da região")
		for entry: Dictionary in m.roll_loot():
			_expect(not root.get_node("ItemDB").is_legendary(entry.item_id), "assalto: sem lendário")
	await _kill(e)
	await _ends(e, "luta")
	# Sem uma moeda.
	inv.gold = 0
	e = await _start("robbers")
	await _wait_until(func() -> bool: return panel.visible, 30.0)
	await _press_ok(e, "bolsos vazios")
	await _shut()
	_expect(e.leaving, "assalto: sem ouro, vão embora")
	await _ends(e, "sem ouro")
	# Fama.
	stats.level = 60
	inv.gold = 500
	e = await _start("robbers")
	await _wait_until(func() -> bool: return panel.visible, 30.0)
	await _press_ok(e, "com quem")
	await _shut()
	_expect(inv.gold == 500 and e.leaving, "assalto: fogem de quem é muito mais forte")
	await _ends(e, "fama")
	# Correr para longe.
	e = await _start("robbers")
	await _goto(places["altarrubra"])
	await _ends(e, "fuga para a cidade")
	stats.level = 30

func _ev_wreck() -> void:
	for option: Array in [["A carga é sua", "give"], ["Metade da carga", "half"]]:
		var e: Object = await _start("wreck")
		var at: Vector2i = grid.world_to_cell(e._wreck.global_position)
		_expect(not grid.can_enter(at), "destroços: bloqueiam a célula")
		_expect(e.alive().size() >= 2, "destroços: atacantes por perto")
		await _goto(at + Vector2i(2, 2))
		await create_timer(0.4).timeout
		await _shot("destrocos_%s" % option[1])
		e._wreck.interact(player)
		_expect(not panel.visible, "destroços: não dá para mexer com inimigo perto")
		await _kill(e)
		_expect(await _wait_until(func() -> bool: return not e.people.is_empty() and not e.people[0].busy(), 20.0), "destroços: o dono aparece")
		var gold: int = inv.gold
		e._wreck.interact(player)
		await process_frame
		await _press_ok(e, option[0])
		_expect(inv.gold > gold and e.phase == option[1], "destroços: paga (%s)" % option[1])
		await _shut()
		await _ends(e, option[1])
		_expect(grid.can_enter(at), "destroços: célula liberada")

func _ev_merchant() -> void:
	var e: Object = await _start("merchant")
	await _shot_near(e, "mercador")
	await _meet(e)
	await _press_ok(e, "notícias")
	await _shut()
	await _meet(e)
	await _press_ok(e, "mercadorias")
	await _wait_frames(3)
	var shop := current_scene.get_node("ShopPanel")
	_expect(shop.visible, "mercador: abre a loja")
	_expect(root.get_node("ShopDB").get_shop("inn_trader_estrada").stock.size() >= 8, "mercador: tem estoque")
	shop._close() if shop.has_method("_close") else shop.hide()
	paused = false
	await _wait_frames(3)
	await _goto(places["cruz"])
	await _ends(e)

func _ev_wounded() -> void:
	for trap: bool in [false, true]:
		for arg: Array in ([["Não tenho", "no_potion"], ["Dar uma", "healed"]] if not trap else [["Suas botas", "unmasked"], ["Dar uma", "fight"], ["Não tenho", "fight"]]):
			if inv.gold < 50:
				inv.gold = 50
			inv.add_item("small_health_potion", 1)
			var e: Object = await _start("wounded")
			e.trap = trap
			if not trap and arg[1] == "healed":
				await _shot_near(e, "ferido")
			await _meet(e)
			var gold: int = inv.gold
			await _press_ok(e, arg[0])
			_expect(e.phase == arg[1], "ferido: %s vira %s (%s)" % [arg[0], arg[1], e.phase])
			_expect((inv.gold > gold) == (arg[1] in ["healed", "unmasked"]), "ferido: ouro de %s" % arg[1])
			if panel.visible:
				await _shut()
			if arg[1] == "fight":
				_expect(e.alive().size() >= 2, "ferido: emboscada")
				await _kill(e)
			elif arg[1] == "no_potion":
				await _goto(places["cruz"])
			await _ends(e, arg[1])

func _ev_pilgrims() -> void:
	inv.gold = 300
	var e: Object = await _start("pilgrims")
	await _wait_until(func() -> bool: return e.met, 25.0)
	await _shot_near(e, "peregrinos")
	stats.hp = 5
	await _meet(e)
	await _press_ok(e, "Dar ")
	_expect(stats.hp == stats.max_hp and inv.gold < 300, "peregrinos: bênção cura")
	await _shut()
	await _meet(e)
	_expect(not _labels().any(func(l: String) -> bool: return l.contains("Dar ")), "peregrinos: uma esmola só")
	await _shut()
	await _ends(e)

func _ev_skirmish() -> void:
	var e: Object = await _start("skirmish")
	_expect(e.people.size() == 2 and e.alive().size() >= 2, "guardas: dois lados")
	var at: Vector2i = e.people[0].get_cell()
	await _goto(at + Vector2i(-3, 1))
	Engine.time_scale = 1.0
	await create_timer(1.5).timeout
	await _shot("guardas")
	Engine.time_scale = 6.0
	_expect(e.met, "guardas: visto")
	await _kill(e)
	await _wait_until(func() -> bool: return e.phase == "won")
	_expect(e.helped, "guardas: ajuda conta")
	var gold: int = inv.gold
	await _meet(e)
	_expect(inv.gold > gold, "guardas: pagam")
	await _shut()
	await _ends(e)

func _ev_chase() -> void:
	var e: Object = await _start("chase")
	_expect(await _wait_until(func() -> bool: return e.met, 20.0), "fuga: chega ao jogador (%s, %d pessoas a %s células, %d feras)" % [e.phase, e.people.size(),
		e.people.map(func(a: Node2D) -> int: return e.distance_to(a)), e.alive().size()])
	Engine.time_scale = 1.0
	await _shot("fuga")
	Engine.time_scale = 6.0
	await _kill(e)
	_expect(await _wait_until(func() -> bool: return e.phase == "safe"), "fuga: a salvo (%s)" % e.phase)
	var gold: int = inv.gold
	await _meet(e)
	_expect(inv.gold > gold, "fuga: agradece")
	await _shut()
	await _ends(e, "salvo")
	# Sem ajuda, o viajante cai e o encontro se encerra.
	e = await _start("chase")
	e.people[0].stats.take_damage(99999, null)
	await _wait_until(func() -> bool: return e.phase == "lost")
	_expect(e.phase == "lost", "fuga: viajante cai")
	await _kill(e)
	await _ends(e, "perdido")

func _ev_toll() -> void:
	inv.gold = 900
	log_.deserialize({})
	stats.level = 15
	var e: Object = await _start("toll")
	await _goto(e.people[0].get_cell() + Vector2i(1, 1))
	_expect(await _wait_until(func() -> bool: return panel.visible), "pedágio: param o jogador")
	_expect(panel.lines_label.text.contains("regente") == (e.town.id == "altarrubra"), "pedágio: em Altarrubra cobra em nome do regente")
	await _shot("pedagio")
	await _press_ok(e, "selo")
	_expect(e.phase == "bluff" and panel.lines_label.text.contains("lavado"), "pedágio: insiste com desconhecido")
	await _press_ok(e, "Pagar")
	_expect(inv.gold == 900 - e.coin(1.0), "pedágio: cobra")
	await _shut()
	await _ends(e, "pago")
	_mark_done("court_altarrubra_1")
	_mark_done("court_porto_bruma_1")
	e = await _start("toll")
	var gold: int = inv.gold
	await _goto(e.people[0].get_cell() + Vector2i(1, 1))
	await _wait_until(func() -> bool: return panel.visible)
	await _press_ok(e, "selo")
	_expect(e.phase == "unmasked" and inv.gold > gold, "pedágio: a corte desmascara")
	await _shut()
	await _ends(e, "desmascarado")
	e = await _start("toll")
	await _goto(e.people[0].get_cell() + Vector2i(1, 1))
	await _wait_until(func() -> bool: return panel.visible)
	await _press_ok(e, "ladrão")
	await _wait_frames(2)
	_expect(e.alive().size() == 2, "pedágio: fiscais lutam")
	gold = inv.gold
	await _kill(e)
	await _ends(e, "luta")
	_expect(inv.gold > gold, "pedágio: caixa recuperada")
	e = await _start("toll")
	await _goto(e.people[0].get_cell() + Vector2i(1, 1))
	await _wait_until(func() -> bool: return panel.visible)
	await _shut()
	await create_timer(1.0).timeout
	_expect(e.phase == "ignored" and not panel.visible and e.alive().is_empty(), "pedágio: ignorar não insiste")
	await _goto(places["cruz"])
	await _ends(e, "ignorado")
	stats.level = 30

func _ev_hunter() -> void:
	var e: Object = await _start("hunter")
	await _meet(e)
	await _press_ok(e, "Não é minha")
	await _shut()
	await _ends(e, "recusado")
	e = await _start("hunter")
	await _meet(e)
	await _press_ok(e, "Meio a meio")
	await _press_ok(e, "Vamos")
	await _wait_frames(2)
	_expect(e.phase == "hunt" and is_instance_valid(e.prey) and e.alive().size() == 2, "caçador: procurado e capanga")
	await _goto(e.prey.get_cell() + Vector2i(3, 1))
	Engine.time_scale = 1.0
	await create_timer(0.8).timeout
	await _shot("procurado")
	Engine.time_scale = 6.0
	await _kill(e)
	await _wait_until(func() -> bool: return e.phase == "won")
	var gold: int = inv.gold
	await _meet(e)
	_expect(inv.gold == gold + e.coin(3.0), "caçador: paga a metade")
	await _shut()
	await _ends(e, "caçado")

func _ev_wisp() -> void:
	clock.set_hour(22.0)
	for trap: bool in [false, true]:
		var e: Object = await _start("wisp")
		e.trap = trap
		for i in 6:
			if e.phase != "lead":
				break
			await _goto(grid.world_to_cell(e.light.global_position) + Vector2i(1, 0))
			if i == 1 and not trap:
				Engine.time_scale = 1.0
				await create_timer(0.3).timeout
				await _shot("luz")
				Engine.time_scale = 6.0
			await _wait_until(func() -> bool: return e.light.moving or e.phase != "lead")
			await _wait_until(func() -> bool: return not e.light.moving)
		if trap:
			_expect(e.phase == "fight" and not e.alive().is_empty(), "luz: cilada (%s)" % e.phase)
			await _kill(e)
		await _wait_until(func() -> bool: return e.phase == "chest")
		_expect(e.phase == "chest", "luz: leva ao tesouro (%s)" % e.phase)
		var gold: int = inv.gold
		var chest: Node2D = e.props.back()
		await _goto(grid.world_to_cell(chest.global_position) + Vector2i(1, 0))
		chest.interact(player)
		_expect(inv.gold > gold, "luz: tesouro")
		await _ends(e, "cilada" if trap else "tesouro")
	clock.set_hour(10.0)

# ------------------------------------------------------------------ cidade

func _ev_pickpocket() -> void:
	inv.gold = 1000
	var e: Object = await _start("pickpocket")
	_expect(await _wait_until(func() -> bool: return e.phase == "run", 40.0), "ladrão: esbarra (%s)" % e.phase)
	var loot: int = e._loot
	_expect(loot > 0 and loot <= e.coin(2.0) and inv.gold == 1000 - loot, "ladrão: leva com teto (%d)" % loot)
	await _shot("ladrao")
	await create_timer(2.0).timeout
	_expect(e.people[0].busy(), "ladrão: corre")
	await _goto(e.people[0].get_cell())
	await _wait_until(func() -> bool: return e.phase == "caught")
	_expect(inv.gold > 1000, "ladrão: devolve com sobra (%d)" % inv.gold)
	await _ends(e, "pego")
	inv.gold = 1000
	e = await _start("pickpocket")
	await _wait_until(func() -> bool: return e.phase == "run", 40.0)
	_expect(await _wait_until(func() -> bool: return e.phase == "lost", 60.0), "ladrão: escapa (%s)" % e.phase)
	_expect(inv.gold == 1000 - e._loot, "ladrão: ouro perdido")
	await _ends(e, "escapou")

func _ev_herald() -> void:
	log_.deserialize({})
	for city in ["altarrubra", "bastiao", "porto_bruma", "solmorto", "fortefrio"]:
		var e: Object = await _start("herald", "plains", city)
		if e == null:
			continue
		await _meet(e)
		_expect(panel.lines_label.text.contains("Guilda"), "arauto de %s: notícias" % city)
		if city == "altarrubra":
			await _shot("arauto")
		await _shut()
		await _goto(places["cruz"])
		await _ends(e, city)

func _ev_musician() -> void:
	inv.gold = 500
	var e: Object = await _start("musician")
	await _shot_near(e, "musico")
	await _meet(e)
	await _press_ok(e, "canção")
	_expect(inv.gold == 500 - e.coin(0.4) and panel.lines_label.text.contains("♪"), "músico: canta")
	await _shut()
	await _meet(e)
	_expect(not _labels().any(func(l: String) -> bool: return l.contains("canção")), "músico: uma canção paga por vez")
	await _shut()
	await _goto(places["cruz"])
	await _ends(e)

func _ev_dice() -> void:
	inv.gold = 5000
	var e: Object = await _start("dice")
	await _meet(e)
	for i in 4:
		var gold: int = inv.gold
		var pick: String = ["Menos", "Mais", "Sete", "Menos"][i]
		await _press_ok(e, pick)
		var gain: int = inv.gold - gold
		_expect(gain in ([e._bet, -e._bet] if pick != "Sete" else [e._bet * 4, -e._bet]), "dados: paga certo (%d)" % gain)
	_expect(not await _press("Menos"), "dados: quatro rodadas")
	await _shut()
	await _goto(places["cruz"])
	await _ends(e)

func _ev_dispute() -> void:
	log_.deserialize({})
	for arg: Array in [["pago o pão", "paid"], ["guarda", "guard"], ["palavra", "mediate"]]:
		if arg[1] == "mediate":
			_mark_done("court_altarrubra_1")
		inv.gold = 500
		var e: Object = await _start("dispute")
		if arg[1] == "paid":
			await _shot_near(e, "discussao")
		await _meet(e)
		await _press_ok(e, arg[0])
		_expect(e.phase == arg[1], "discussão: %s" % arg[1])
		await _shut()
		await _ends(e, arg[1])

# ------------------------------------------------------------------ gerais

func _biomes() -> void:
	var mobs := root.get_node("MobDB")
	for biome: String in ROADS:
		for kind: String in Events.data():
			if Events.data()[kind].place != "road":
				continue
			var e: Object = await _start(kind, biome)
			if e == null:
				continue
			_expect(e.biome == biome, "%s: bioma %s (%s)" % [kind, biome, e.biome])
			var r: Vector2i = root.get_node("WorldRegions").level_range(root.get_node("WorldRegions").region_at("overworld", e.cell))
			_expect(e.level >= r.x and e.level <= r.y, "%s: nível %d em %s" % [kind, e.level, biome])
			for m in e.alive():
				_expect(not mobs.get_mob(m.enemy_id).is_empty(), "%s: criatura em %s" % [kind, biome])
			for p in e.people:
				_expect(p.get_node("Visual")._layers.size() > 0 or p.enemy_id != "", "%s: figura de %s em %s" % [kind, p.name, biome])
			for n in e.people + e.props:
				_expect(dir.hidden(grid.world_to_cell(n.global_position)) or kind in ["patrol", "pilgrims", "chase", "skirmish"], "%s: surge fora da tela" % kind)
	dir.clear()
	await _clean("biomas")

func _rhythm() -> void:
	Events.enabled = true
	Events.reset()
	_expect(Events.state().wait >= 75.0, "ritmo: começo sem encontro")
	stats.level = 30
	stats.hp = stats.max_hp
	clock.set_hour(10.0)
	inv.gold = 500
	await _goto(spots.plains[0])
	# Inimigo por perto segura o acaso.
	var foe: Node2D = load("res://scenes/enemies/enemy.tscn").instantiate()
	foe.enemy_id = "plains_wolf"
	foe.position = grid.cell_to_world(grid.nearest_free(spots.plains[0] + Vector2i(5, 0)))
	dir.get_parent().add_child(foe)
	Events.state().wait = 0.1
	dir._calm = 99.0
	await create_timer(1.5).timeout
	_expect(dir.current == null, "ritmo: nada no meio de uma luta")
	_free_mobs()
	dir._calm = 99.0
	Events.state().wait = 0.1
	_expect(await _wait_until(func() -> bool: return dir.current != null, 40.0), "ritmo: encontro começa sozinho")
	if dir.current:
		dir.current.met = true
		var kind: String = dir.current.id
		dir.clear()
		_expect(kind in Events.state().seen and Events.state().wait >= 140.0, "ritmo: um por dia e pausa depois")
		_expect(not kind in dir._draw_order("road"), "ritmo: não repete no dia")
	# Longe da estrada o relógio dos encontros para.
	var wait: float = Events.state().wait
	await _goto(dir.ring(spots.plains[1], 40, 9, 12).filter(func(c: Vector2i) -> bool: return dir.near_street(c) == Vector2i.MAX).front())
	await create_timer(1.0).timeout
	_expect(is_equal_approx(wait, Events.state().wait), "ritmo: só conta na estrada")
	# Novo dia, lista nova; de noite não há mercador nem arauto.
	Events.state().day = 0
	await _goto(spots.plains[0])
	await create_timer(0.6).timeout
	_expect(Events.state().seen.is_empty(), "ritmo: o dia vira")
	clock.set_hour(23.0)
	_expect(not "merchant" in dir._draw_order("road") and "wisp" in dir._draw_order("road"), "ritmo: a hora pesa")
	stats.level = 1
	_expect(not "robbers" in dir._draw_order("road"), "ritmo: novato em paz")
	stats.level = 30
	Events.enabled = false
	dir.clear()
	clock.set_hour(10.0)

## A montaria não bloqueia os encontros: o relógio acompanha o passo e quem
## segue o jogador não fica para trás.
func _riding() -> void:
	var mounts := root.get_node("Mounts")
	var riding: Node = player.get_node("Riding")
	mounts.owned.assign(["chestnut" if mounts.catalog().has("chestnut") else mounts.catalog().keys()[0]])
	mounts.active = mounts.owned[0]
	await _goto(spots.plains[0])
	_expect(riding.call_mount(), "montado: chama a montaria na estrada")
	dir._heading = Vector2.ZERO
	_expect(is_equal_approx(dir.pace(), 1.0), "montado: parado, o relógio anda igual")
	# Montado só vale o que está à frente: siga para onde a estrada vai.
	dir._heading = Vector2(dir.far_street() - grid.cell_of(player)).normalized()
	_expect(is_equal_approx(dir.pace(), 1.0 + riding.bonus()) and dir.pace() > 1.2, "montado: andando, o relógio acelera (%.2f)" % dir.pace())
	Events.reset()
	Events.enabled = true
	Events.state().wait = 0.1
	dir._calm = 99.0
	_expect(await _wait_until(func() -> bool: return dir.current != null, 40.0), "montado: encontro começa sozinho")
	Events.enabled = false
	dir.clear()
	var e: Object = await _start("patrol")
	if e != null:
		var soldier: Node = e.people[0]
		e.phase = "with"
		for p: Node in e.people:
			p.route.clear()
			p.follows = true
		# O mais longe do soldado (de perto ele não precisa correr) sem passar
		# de onde o encontro é deixado para trás.
		var from: Vector2i = grid.cell_of(soldier)
		var limit: int = e.LEFT_BEHIND - 6
		var far: Vector2i = dir.ring(grid.cell_of(player), 60, 9, 12).filter(func(c: Vector2i) -> bool:
			return grid.cell_distance(c, from) <= limit).reduce(func(a: Vector2i, b: Vector2i) -> Vector2i:
			return a if grid.cell_distance(a, from) >= grid.cell_distance(b, from) else b)
		await _goto(far)
		if not riding.is_mounted():
			riding.call_mount()
		await create_timer(0.6).timeout
		if not _expect(is_instance_valid(soldier), "montado: a escolta continua no encontro"):
			return
		_expect(soldier.move_speed >= player.get_move_speed() - 1.0 and soldier.move_speed > 180.0, "montado: a escolta corre no passo da montaria (%.0f)" % soldier.move_speed)
		await _wait_until(func() -> bool: return grid.cell_distance(grid.cell_of(soldier), grid.cell_of(player)) <= 4, 8.0)
		await create_timer(0.4).timeout
		_expect(soldier.move_speed < 100.0, "montado: perto, a escolta volta ao passo normal (%.0f)" % soldier.move_speed)
	dir.clear()
	riding.dismount()

func _ignore() -> void:
	# Ninguém viu: some sem contar no dia.
	Events.reset()
	var e: Object = await _start("merchant")
	await _goto(places["porto_bruma"])
	await _wait_until(func() -> bool: return dir.current == null)
	_expect(dir.current == null and not e.met and Events.state().seen.is_empty(), "ignorar: sem marca no dia")
	await _clean("ignorar")
	# Dormir ou viajar encerra.
	e = await _start("robbers")
	clock.advance(2.0)
	_expect(dir.current == null and e.over, "ignorar: o tempo salta e o encontro some")
	await _clean("salto de tempo")
	# Morrer também.
	e = await _start("chase")
	bus.player_died.emit()
	_expect(dir.current == null, "ignorar: queda encerra")
	await _clean("queda")

func _saving() -> void:
	Events.reset()
	Events.state().seen.append("patrol")
	inv.gold = 777
	var e: Object = await _start("robbers")
	_expect(e != null and saves.save_game(), "salvar no meio de um encontro")
	Events.reset()
	_expect(saves.load_game(), "carregar")
	await _wait_frames(6)
	_hero()
	_expect(dir.current == null and dir.get_child_count() == 1, "carregar: o encontro não volta")
	_expect(inv.gold == 777, "carregar: ouro intacto")
	_expect(Events.state().seen == ["patrol"] and Events.state().wait >= 75.0, "carregar: ritmo guardado")
	# Partida anterior aos encontros.
	Events.deserialize({})
	_expect(Events.state().seen.is_empty() and Events.state().wait >= 75.0, "partida antiga: começa do zero")
