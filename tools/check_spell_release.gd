extends "res://tools/check_menu_v8.gd"
## godot --headless --fixed-fps 60 --script res://tools/check_spell_release.gd
## -- --sheet=<arquivo.png> salva uma amostra com renderização ativa.
func _run() -> void:
	var vfx := _g("VFX")
	var db := _g("SpellDB")
	var audio := _g("GameAudio")
	var script := load("res://scripts/vfx/spell_release.gd")
	var scene := Node2D.new()
	root.add_child(scene)
	current_scene = scene
	var caster := Node2D.new()
	scene.add_child(caster)
	var styles := {}
	var count := 0
	for id in db.all_ids():
		var spell: Dictionary = db.get_spell(id)
		var style: String = script.style_for(id, spell)
		_check(not style.is_empty(), id + " sem desenho")
		_check(audio.DETAILS.has(audio._casts.get(id, "")), id + " sem som")
		var fx: Node2D = vfx.release(id, spell, caster, Vector2.RIGHT)
		_check(fx != null, id)
		styles[style] = id
		count += 1
		if count % 20 == 0:
			await create_timer(.15).timeout
	for clip in audio.DETAILS.values().filter(func(c): return not c.is_empty()):
		_check(audio._clip("cast_" + clip) is AudioStreamWAV, clip)
	await create_timer(.85).timeout
	_check(vfx.active_count() == 0, "efeitos encerrados")
	_check(get_nodes_in_group("day_light").is_empty(), "luzes encerradas")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sheet="):
			await _sheet(arg.trim_prefix("--sheet="),scene,styles.values())
	print("check_spell_release: ",count," habilidades, ",styles.size()," estilos, ",_fails.size()," falhas")
	quit(0 if _fails.is_empty() else 1)

func _sheet(path: String, scene: Node2D, ids: Array) -> void:
	root.size_changed.disconnect(root.get_node("GameOptions").screen._fit)
	root.content_scale_size = Vector2i(600,480)
	root.size = Vector2i(600,480)
	RenderingServer.set_default_clear_color(Color("192331"))
	for i in ids.size():
		var actor := Node2D.new()
		scene.add_child(actor)
		actor.position = Vector2(60 + i%5*120,60+floori(i/5.0)*120)
		var id: String = ids[i]
		var spell: Dictionary = _g("SpellDB").get_spell(id)
		var vfx := _g("VFX")
		vfx.spawn(vfx.spell_vfx(spell,"cast"),actor.position,{"target":actor,"dir":Vector2.RIGHT})
		var fx: Node2D = vfx.release(id,spell,actor,Vector2.RIGHT)
		if fx.style == "dash":
			actor.position.x += 30
	await create_timer(.13).timeout
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(path) == OK,"captura")
