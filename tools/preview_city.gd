extends "res://tools/check_quest_content.gd"
## Fotos das cidades dentro do jogo, uma da metade norte e outra da sul.
## Godot --path . --script res://tools/preview_city.gd -- --save-path=<pasta temporária>/ --shots=<pasta> [--place=altarrubra] [--at=dx,dy] [--zoom=0.4]
## `--at` troca as duas metades por uma foto só, a tantas células da praça.

func _run() -> void:
	if not _prepare():
		return
	var args := {}
	for a in OS.get_cmdline_user_args():
		args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	grid = root.get_node("Grid")
	change_scene_to_file("res://scenes/main.tscn")
	await _wait_frames()
	current_scene.get_node("ClassSelect")._on_chosen("knight")
	await _wait_frames()
	player = current_scene.get_node("Player")
	load("res://scripts/globals/debug_mode.gd").godmode = true
	await _shoot(args)
	quit()

func _shoot(args: Dictionary) -> void:
	root.size = Vector2i(1600, 1000)
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world_layout.json"))
	var camera: Camera2D = player.get_node("Camera2D")
	for s: Dictionary in layout.settlements:
		if s.id != args.get("--place", s.id) or (s.type == "village" and not args.has("--place")):
			continue
		var spots := {"norte": Vector2i(-4, -20), "sul": Vector2i(-4, 18)}
		if args.has("--at"):
			spots = {args["--at"]: Vector2i(int(args["--at"].get_slice(",", 0)), int(args["--at"].get_slice(",", 1)))}
		for name: String in spots:
			player.global_position = grid.cell_to_world(Vector2i(int(s.cell[0]), int(s.cell[1])) + spots[name])
			player.visible = false
			camera.zoom = Vector2.ONE * float(args.get("--zoom", "0.58"))
			camera.reset_smoothing()
			for ui in current_scene.find_children("*", "CanvasLayer", true, false):
				ui.visible = false
			await create_timer(1.6).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s_%s.png" % [args["--shots"], s.id, name])
