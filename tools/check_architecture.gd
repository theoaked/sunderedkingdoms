extends SceneTree
## godot --headless --path . --script res://tools/check_architecture.gd
## Para capturas, omita --headless e acrescente -- --shots=<diretório>
var errors := 0
var shots := ""
var camera := Camera2D.new()

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") and DisplayServer.get_name() != "headless":
			shots = arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	_check_maps.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		printerr(message)

func capture(id: String, center: Vector2) -> void:
	if shots.is_empty():
		return
	camera.position = center
	camera.force_update_scroll()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots.path_join(id+".png"))

func _check_maps() -> void:
	root.add_child(camera)
	camera.zoom = Vector2(2,2)
	camera.make_current()
	var Art := load("res://scripts/world/architecture.gd")
	var ids: Array = Art.MATERIALS.slice(5)
	check(Art.STATUES.get_size() == Vector2(8, Art.MATERIALS.size()) * 64, "Atlas dos Oito")
	for key in ["wall_end", "gate_e", "gate_s", "merlon"]:
		check(Art.ITEMS.has(key) and Art.Relics.texture(key) == null, "Peça da muralha trocada por objeto: " + key)
	check(Art.PROPS.get_size() == Vector2(Art.ITEMS.size(),Art.MATERIALS.size()) * 64, "Dimensões da mobília")
	check(Art.WALLS.get_size() == Vector2(32,15+ids.size()) * 32, "Dimensões das paredes")
	# O recorte opaco avança sobre os pés do personagem, nunca sobre o centro.
	var atlas: Image = Art.WALLS.get_image()
	for style in range(5,Art.MATERIALS.size()):
		for mask in 8:
			var origin := Vector2i(24+mask, style+10)*32
			check(atlas.get_pixelv(origin+Vector2i(16,16)).a==0, "Centro do piso encoberto")
			check((atlas.get_pixelv(origin+Vector2i(16,27)).a>0)==bool(mask&1), "Face sul incorreta")
			check((atlas.get_pixelv(origin+Vector2i(27,16)).a>0)==bool(mask&2), "Face leste incorreta")
	var world := (load("res://scenes/world/world_overworld.tscn") as PackedScene).instantiate()
	root.add_child(world)
	await process_frame
	await process_frame
	var targets := []
	# Os finais (data/finales) usam o tema do material do mapa.
	var finales: Script = load("res://scripts/world/finale_map.gd")
	var entrances: Array = finales.all().keys().filter(func(id: String) -> bool: return finales.def(id).has("entrance"))
	for node in get_nodes_in_group("map_exit"):
		targets.append(node.target_map)
		check((finales.material(node.target_map) if finales.has(node.target_map) else node.target_map) in ids, "Entrada sem tema em " + str(node.position))
	check(targets.size() == ids.size() + entrances.size(), "Quantidade de entradas")
	var places := {"bastiao":Vector2i.ZERO, "muralha":Vector2i(0,10), "porto":Vector2i(469,70),
		"neve":Vector2i(105,-156), "ruinas":Vector2i(271,-188), "planicie":Vector2i(220,-19),
		"deserto":Vector2i(105,150), "tribo":Vector2i(180,115), "vila":Vector2i(-41,120),
		"entrada":Vector2i(140,175), "comercio":Vector2i(-9,-15), "banco":Vector2i(111,-192),
		"guilda":Vector2i(99,128)}
	# Carregada aqui: usa autoloads, que não existem quando este script compila.
	var geo: Script = load("res://scripts/world/geography.gd")
	# Células da geografia 600 × 450; a tabela da migração dá as atuais.
	for place in places:
		places[place] = geo.to_new(places[place])
	camera.zoom = Vector2.ONE
	await capture("corte",Vector2(-28,-9)*32)
	await capture("oficinas",Vector2(-7,-18)*32)
	await capture("bairro", Vector2(0,-17*32))
	await capture("mercado", Vector2(geo.to_new(Vector2i(220,-18)))*32)
	await capture("aldeia", Vector2(geo.to_new(Vector2i(-50,120)))*32)
	camera.zoom = Vector2(2,2)
	for s in JSON.parse_string(FileAccess.get_file_as_string("res://data/world_layout.json")).settlements:
		if s.type in ["city","port"]:
			var center := Vector2i(int(s.cell[0]),int(s.cell[1]))
			var hall := center + Vector2i(-28 if s.id == "bastiao" else -26,-12)
			await capture("palacio_"+s.id,Vector2(hall*32+Vector2i(16,0)))
	for place in places:
		await capture(place, Vector2(places[place]*32))
	camera.zoom = Vector2(4,4)
	await capture("torres_leste",Vector2(19*32+16,0))
	await capture("torres_sul",Vector2(0,10*32+16))
	await capture("barril",Vector2(-48*32+16,122*32+16))
	camera.zoom = Vector2(2,2)
	world.free()
	for id in ids:
		check(id in targets, "Falta a entrada de " + id)
		var interior := (load("res://scenes/world/world_"+id+".tscn") as PackedScene).instantiate()
		root.add_child(interior)
		var relief := interior.get_node_or_null("DungeonRelief")
		check(relief != null and relief._style == Art.MATERIALS.find(id), id + " sem tema")
		if relief:
			var count := 0
			var ground: TileMapLayer = interior.get_ground()
			for cell in ground.get_used_cells():
				var data := ground.get_cell_tile_data(cell)
				var key := String(data.get_custom_data("name"))
				if key.contains("wall") or key.begins_with("brick_gray"):
					count += 1
					check(data.get_collision_polygons_count(0)>0, id+" parede sem colisão "+str(cell))
			check(count > 0 and count == relief._solids.size(), id+" paredes ausentes")
			print(id, " - ", count, " blocos")
		if id == "dg_tumba":
			var chest := interior.get_node_or_null("RewardChest")
			check(chest != null, "Falta o baú de recompensa")
			if chest:
				var manager := root.get_node("WorldManager")
				var closed: Rect2 = chest.sprite.texture.region
				camera.zoom = Vector2(5,5)
				await capture("bau_fechado",chest.global_position)
				manager.mark_chest_opened(chest.chest_id)
				chest._refresh_look()
				var opened: Rect2 = chest.sprite.texture.region
				check(opened.position.x != closed.position.x and opened.position.y == closed.position.y, "Tampa e estilo do baú")
				await capture("bau_aberto",chest.global_position)
				manager.opened_chests.erase(chest.chest_id)
				chest._refresh_look()
				camera.zoom = Vector2(2,2)
		await capture(id, interior.get_node("PlayerSpawn").position)
		if relief and id in ["cave","dg_tumba","dg_cripta_gelo"]:
			await _check_front(interior, relief, id)
		await process_frame
		interior.free()
		await process_frame
	camera.free()
	await process_frame
	print("check_architecture: ", errors, " falhas")
	quit(int(errors>0))

func _check_front(interior: Node, relief: Node, id: String) -> void:
	var camera_cell := Vector2i(interior.get_node("PlayerSpawn").position / 32)
	var wall := Vector2i.ZERO
	var best := INF
	for c: Vector2i in relief._floors:
		if not relief._solids.has(c + Vector2i.DOWN) or not relief._floors.has(c+Vector2i.UP):
			continue
		if not relief._floors.has(c+Vector2i.LEFT) or not relief._floors.has(c+Vector2i.RIGHT):
			continue
		if c.distance_to(camera_cell)<best:
			wall = c
			best = c.distance_to(camera_cell)
	check(best < INF, "Sem parede de teste em "+id)
	check(relief._front.z_index+relief.z_index > 0, "Parede atrás do jogador em "+id)
	if shots.is_empty() or best == INF:
		return
	var actor := Node2D.new()
	actor.add_child(load("res://scripts/visual/character_visual.gd").new())
	root.add_child(actor)
	var center := Vector2(wall*32)+Vector2(16,16)
	camera.zoom = Vector2(5,5)
	actor.position = center - Vector2(0,32)
	await capture(id+"_antes",center)
	actor.position = center
	await capture(id+"_parede",center)
	actor.free()
	camera.zoom = Vector2(2,2)
