extends "res://tools/check_architecture.gd"
## Com --shots=<pasta> registra cruzamentos, fachadas e tochas no próprio Godot.

func _check_maps() -> void:
	root.add_child(camera)
	camera.make_current()
	var world := (load("res://scenes/world/world_overworld.tscn") as PackedScene).instantiate()
	root.add_child(world)
	await process_frame
	await process_frame
	for s in JSON.parse_string(FileAccess.get_file_as_string("res://data/world_layout.json")).settlements:
		if not s.type in ["city","port"]:
			continue
		var center := Vector2(s.cell[0], s.cell[1])
		_check_paving(world.get_node("OverworldRelief"), Vector2i(center), s.id)
		camera.zoom = Vector2(.30,.30)
		await capture(s.id + "_planta", (center + Vector2(-3,-1))*32)
		camera.zoom = Vector2.ONE
		await capture(s.id + "_casas", (center + Vector2(20,15))*32)
		camera.zoom = Vector2(2,2)
		await capture(s.id + "_lojas", (center + Vector2(14,-26))*32)
		await capture(s.id + "_avenida", (center + Vector2(0,16))*32)
	world.free()
	var art: Script = load("res://scripts/world/architecture.gd")
	var total := 0
	for id in art.MATERIALS.slice(5):
		var dungeon := (load("res://scenes/world/world_"+id+".tscn") as PackedScene).instantiate()
		root.add_child(dungeon)
		# Os spawners só anexam as criaturas no fim do quadro.
		await process_frame
		await process_frame
		var ground: TileMapLayer = dungeon.get_ground()
		var objects := ground.get_node("../Objects") as TileMapLayer
		var cells := objects.get_used_cells_by_id(0,Vector2i(1,5))
		var relief := dungeon.get_node("DungeonRelief")
		total += cells.size()
		check(relief._torches.size() == cells.size() and relief._glows.size() == cells.size(), id+" luzes")
		for torch: Sprite2D in relief._torches:
			var rect := torch.get_rect()
			rect.position += torch.position
			var cell := objects.local_to_map(rect.get_center())
			check(cell in cells and Rect2(Vector2(cell*32),Vector2(32,32)).encloses(rect), id+" tocha fora da célula")
		if not cells.is_empty():
			var frame: int = relief._torches[0].frame
			relief._process(1.0/art.TORCH_FPS)
			check(relief._torches[0].frame == (frame + 1) % 8, id+" chama parada")
		if cells.size() and id in ["crypt", "dg_mina", "dg_cripta_gelo", "dg_abismo"]:
			camera.zoom = Vector2(4,4)
			await capture(id, objects.map_to_local(cells[cells.size()/2]))
			if id == "crypt" and not shots.is_empty():
				relief.set_process(false)
				for i in 8:
					relief._process(1.0/art.TORCH_FPS)
					await capture("chama%d" % i, objects.map_to_local(cells[cells.size()/2]))
		dungeon.free()
		await process_frame
	camera.free()
	await process_frame
	print(total, " tochas")
	print("check_city_paving: %d falhas" % errors)
	quit(1 if errors else 0)

func _check_paving(relief: Node, center: Vector2i, city: String) -> void:
	var plan: Script = load("res://scripts/world/city_paving.gd")
	var lots: Array[Rect2i] = [plan.PALACE]
	for b in relief._lots:
		if plan.INNER.has_point(b.rect.position - center):
			lots.append(Rect2i(b.rect.position - center, b.rect.size))
	check(lots.size() == 22, city + " plantas")
	for lot in lots:
		var area := lot.grow(1).intersection(plan.INNER)
		for y in range(area.position.y,area.end.y):
			for x in range(area.position.x,area.end.x):
				var pos := Vector2i(x,y)
				check(relief._walks.has(center+pos) != lot.has_point(pos), "%s calçada em %s" % [city,pos])
	for pos: Vector2i in plan.paving(lots):
		var ground: String = relief._tile(relief.ground, center+pos)
		check(ground.trim_suffix("_0").trim_suffix("_1") in relief.PAVED, "%s piso em %s" % [city,pos])
		if relief._walks.has(center+pos):
			var item: String = relief._tile(relief.objects, center+pos)
			check(not item in relief.TREES and item != "well", "%s obstáculo %s em %s" % [city,item,pos])
	for n in range(-37, 35):
		for offset in range(-2,3):
			var p := Vector2i(offset,n)
			if not plan.PLAZA.has_point(p):
				check(relief._walks.has(center+p) == (absi(offset)==2), "%s avenida em %s" % [city,p])
	for n in range(-45,38):
		for offset in range(-2,3):
			var p := Vector2i(n,offset)
			if not plan.PLAZA.has_point(p):
				check(relief._walks.has(center+p) == (absi(offset)==2), "%s rua em %s" % [city,p])
	print(city," ",lots.size()," prédios")
