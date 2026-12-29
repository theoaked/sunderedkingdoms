extends "res://tools/check_quest_content.gd"
## Godot --headless --script res://tools/check_quest_pickups.gd -- --save-path=<temporário>/

func _run() -> void:
	if not _prepare():
		return
	if not shots.is_empty():
		DirAccess.make_dir_recursive_absolute(shots)
	log_ = root.get_node("QuestLog")
	db = root.get_node("QuestDB")
	grid = root.get_node("Grid")
	var art: Script = load("res://scripts/world/prop_art.gd")
	var pickups := 0
	var quests := {}
	for id: String in db.all_ids():
		for step: Dictionary in db.steps(id):
			if step.type != "use":
				continue
			for p: Dictionary in step.points:
				var kind: String = p.get("kind",step.get("kind","clue"))
				if not p.get("pickup",step.get("pickup",false)):
					continue
				_expect(not step.get("keep",false),id+" mantém objeto recolhido")
				_expect(art.texture(kind) != null,id+" sem arte de coleta")
				quests[id] = true
				pickups += 1
	change_scene_to_file("res://scenes/main.tscn")
	await _wait_frames()
	current_scene.get_node("ClassSelect")._on_chosen("knight")
	await _wait_frames()
	player = current_scene.get_node("Player")
	panel = current_scene.get_node("DialoguePanel")
	await _close()
	var id := "inicio_eixo"
	var qw := _quest_world()
	log_.deserialize({"quests": {id: {"status": 1, "step": 1}}})
	qw._sync()
	await process_frame
	for i in 3:
		var point: Node = qw.state_of(id).nodes[i]
		var cell: Vector2i = grid.cell_of(point)
		await _goto(point.approach_cell)
		if i == 0:
			await _wait_frames(8)
			await _shot("before")
		_expect(not grid.is_walkable(cell) and point.can_interact(),"caixote antes do uso")
		var texture: Texture2D = art.texture(point._relic())
		point.interact(player)
		_expect(not point.visible and not point.can_interact(), "coleta duplicada")
		_expect(grid.is_walkable(cell) and not grid._astar.is_point_solid(cell), "colisão residual")
		var item := qw.get_node_or_null("QuestPickup") as Sprite2D
		if not _expect(item != null and item.texture == texture,"mesma arte na coleta %d" % i):
			break
		var start := item.position
		await create_timer(.17).timeout
		_expect(is_instance_valid(item) and item.position != start,"caixote em movimento")
		if i == 0:
			await _shot("pickup")
		await create_timer(.34).timeout
		_expect(not is_instance_valid(item),"fim da animação")
		if i == 0:
			await _shot("after")
			log_.deserialize(log_.serialize())
			qw._sync()
			await process_frame
			var restored: Node = qw.state_of(id).nodes[0]
			_expect(not restored.visible and grid.is_walkable(cell),"caixa reapareceu ao carregar")
			_expect(not qw.has_node("QuestPickup"),"animação repetida ao carregar")
	_expect(log_.step_index(id) == 2,"última caixa avança a missão")
	print("check_quest_pickups: %d pontos em %d missões, %d falhas" % [pickups,quests.size(),failures])
	quit(1 if failures else 0)
