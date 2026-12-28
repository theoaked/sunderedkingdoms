extends SceneTree
## Godot --windowed --script res://tools/preview_relics.gd -- --output=<arquivo.png>
const ART := preload("res://scripts/world/prop_art.gd")
const TITLE := preload("res://assets/ui/fonts/Jacquard24-Regular.ttf")
const LABEL := preload("res://assets/ui/fonts/Jersey10-Regular.ttf")

func _initialize() -> void:
	_preview.call_deferred()

func _preview() -> void:
	var path := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			path = arg.trim_prefix("--output=")
	if path.is_empty() or DisplayServer.get_name() == "headless":
		quit(1)
		return
	var view := SubViewport.new()
	view.size = Vector2i(1440,1820)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var sheet := Node2D.new()
	view.add_child(sheet)
	sheet.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sheet.draw.connect(_draw.bind(sheet))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var err := view.get_texture().get_image().save_png(path)
	quit(0 if err == OK else 1)

func _draw(sheet: Node2D) -> void:
	var gold := Color("eec487")
	sheet.draw_rect(Rect2(0,0,1440,1820),Color("101520"))
	sheet.draw_string(TITLE,Vector2(0,75),"Reinos Partidos",HORIZONTAL_ALIGNMENT_CENTER,1440,76,gold)
	for i in 4:
		var pos := Vector2(24+704*(i%2),140+750*(i>>1))
		var title: String = ["Cidades e comércio","Crônicas e costumes","Estradas e ruínas","Ofícios e mecanismos"][i]
		sheet.draw_string(LABEL,pos,title,HORIZONTAL_ALIGNMENT_CENTER,680,35,Color("ffe9c5"))
		sheet.draw_line(pos+Vector2(0,12),pos+Vector2(680,12),Color("755538"),2)
		for j in 16:
			var p := pos+Vector2(172*(j%4),22+172*(j>>2))
			sheet.draw_rect(Rect2(p,Vector2(166,166)),Color("1e2735"))
			var key: String = ART.KEYS[i*16+j]
			sheet.draw_set_transform(p+Vector2(51,83 if key in ["fountain","sol_font"] else 88),0,Vector2.ONE*2)
			ART.draw(sheet,Vector2.ZERO,key)
			sheet.draw_set_transform(Vector2.ZERO)
	sheet.draw_string(LABEL,Vector2(0,1640),"Detalhes das crônicas",HORIZONTAL_ALIGNMENT_CENTER,1440,35,Color("ffe9c5"))
	for i in ART.CARVINGS.size():
		sheet.draw_set_transform(Vector2(42+176*i,1660),0,Vector2.ONE*4)
		ART.draw(sheet,Vector2.ZERO,ART.CARVINGS[i])
		sheet.draw_set_transform(Vector2.ZERO)
