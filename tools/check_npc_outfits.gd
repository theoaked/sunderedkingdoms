extends "res://tools/check_menu_v8.gd"
## --script res://tools/check_npc_outfits.gd -- --save-path=<pasta de teste>/ [--shots=<pasta>]

const FACES := [Vector2.UP, Vector2.LEFT, Vector2.DOWN, Vector2.RIGHT]
var _visual: Script

func _make(parent: Node, look: String, actor := "") -> Node:
	var person := Node2D.new()
	person.set_meta("appearance_id", look)
	person.set_meta("outfit_actor", actor)
	parent.add_child(person)
	var visual := _visual.new() as Node2D
	person.add_child(visual)
	visual.set_process(false)
	return visual

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		quit(2)
		return
	_visual = load("res://scripts/visual/character_visual.gd")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") and DisplayServer.get_name() != "headless":
			_shots = arg.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/npc_outfits.json"))
	var ids: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/appearance.json")).npcs
	for f in DirAccess.get_files_at("res://data/appearance"):
		if f.ends_with(".json"):
			ids.merge(JSON.parse_string(FileAccess.get_file_as_string("res://data/appearance/" + f)).get("npcs", {}))
	for id: String in ids:
		_check(data.looks.has(id), "sem roupa " + id)
	var cases: Dictionary = data.looks.duplicate()
	cases.merge(data.variants)
	var seen := {}
	# O mapa mantém texturas compartilhadas vivas. Aqui testamos um ator por vez.
	var textures := {}
	for path: String in cases:
		var look := path.get_slice("/", 0)
		_check(ids.has(look), "sem entrada " + look)
		var v := _make(root, look, path.get_slice("/", 1))
		var key: String = cases[path]
		seen[key] = true
		_check(v._outfit != null and v._outfit.index == int(key)-1, path)
		_check(v._base_layers[0] == "plb_base" and v.native, "corpo " + path)
		_check(is_equal_approx(v.lpc_scale, ids[look].get("scale", 1.0)), "escala " + path)
		var gear: Dictionary = v._equipped
		var body: Sprite2D
		for l in v._layers:
			textures[l.texture] = l.tex
			if l.part == "plb_base":
				body = l.sprite
			for anim in ["walk", "slash", "shoot", "spellcast", "hurt"]:
				# As duas peças do jogador usam a pose parada no disparo.
				if anim == "shoot" and l.part in ["plb_mage_robe","plb_plate_armor"]:
					_check(not gear.has("weapon") or gear.weapon != "short_bow", "arqueiro " + path)
					continue
				_check(l.anims.has(anim), path + " " + anim)
		for row in 4:
			v.face(FACES[row])
			v.set_motion(FACES[row]*60.0)
			for col in 9:
				if col:
					v._tick_lpc(.1)
				_check(body.region_rect.position == Vector2(col, row)*64, "passada " + path)
				var held := 0
				for l in v._layers:
					if l.has("held") and l.sprite.visible:
						held += 1
						var front: bool = row == 2 or (row == 1 and l.held == "shield") or (row == 3 and l.held != "shield")
						_check((l.sprite.get_index() > v._outfit.head.get_index()) == front, "ordem " + path)
				_check(held == gear.size(), "equipamento " + path)
				for s: Sprite2D in [v._outfit.head, v._outfit.torso]:
					_check(Rect2(Vector2.ZERO, s.texture.get_size()).encloses(s.region_rect), "atlas " + path)
			v.set_motion(Vector2.ZERO)
			v._tick_lpc(.1)
		for action in ["slash","spellcast","shoot","hurt"]:
			v._anim = action
			for col in 8:
				v._frame = col
				v._apply_frame()
				_check(body.region_rect.position.x == 64*col, action + " " + path)
				if action == "shoot":
					for l in v._layers:
						if not l.anims.has("shoot"):
							_check(l.sprite.visible and l.sprite.region_rect.position == Vector2(0,192), "repouso " + path)
		v.get_parent().free()
	_check(seen.size() == data.outfits.size(), "fichas sem uso")
	if not _shots.is_empty():
		await _gallery()
		await _world()
	print("check_npc_outfits: %d fichas, %d ok, %d falha(s)" % [seen.size(), _oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

func _gallery() -> void:
	var board := Node2D.new()
	root.add_child(board)
	var bg := ColorRect.new()
	bg.color = Color("#dcd8ca")
	bg.size = Vector2(1280,720)
	board.add_child(bg)
	var looks := ["court_bastiao","folk_patrol_altarrubra","folk_baker_fortefrio","porto_marejada",
			"market_magia_solmorto","blacksmith","mundo_toco","mundo_jonas","mundo_uivos"]
	var copies := []
	for i in looks.size():
		for row in 4:
			var v := _make(board, looks[i])
			v.get_parent().position = Vector2(76+i*141, 119+row*174)
			v.get_parent().scale = Vector2(4,4)
			v.face(FACES[[2,1,3,0][row]])
			copies.append(v)
	await _shot("direcoes.png")
	for col in range(1,9):
		for v in copies:
			v._frame = col
			v._apply_frame()
		await _shot("passo%d.png" % col)
	board.free()

func _world() -> void:
	await _new_game("knight")
	var p := _player()
	var camera := root.get_camera_2d()
	for id in ["court_bastiao", "market_carpintaria_altarrubra", "market_guilda_porto_bruma", "court_solmorto", "market_guilda_fortefrio"]:
		var found := false
		for npc in get_nodes_in_group("npc"):
			if npc.get("npc_id") != id:
				continue
			found = true
			p._mover.teleport(npc.global_position + Vector2.DOWN*64)
			await _wait(30)
			camera.zoom = Vector2(3,3)
			camera.reset_smoothing()
			await _shot(id + ".png")
			break
		_check(found, "local " + id)
	_main.queue_free()
	await _wait(3)
