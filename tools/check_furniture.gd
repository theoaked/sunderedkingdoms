extends "res://tools/check_menu_v8.gd"
## Mobília: todo tipo, estilo e face tem desenho; itens com nome, preço e
## ícone; âncoras, luzes, plantas grandes e aparência dos NPCs novos.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_furniture.gd -- --save-path=<tmp>/
##
## Com janela e `--shots=<pasta>`, desenha uma sala por estilo com FurnitureArt.

const STYLES := ["bastiao", "altarrubra", "porto_bruma", "solmorto", "fortefrio"]
const FACES := ["s", "e", "w", "n"]
## kind: [tamanho para o sul, sólido, função, à venda] — seção 3 do plano.
const CONTRACT := {
	"bed": [Vector2i(1, 2), true, "sleep", true], "bed_double": [Vector2i(2, 2), true, "sleep", true],
	"wardrobe": [Vector2i(2, 1), true, "store", true], "chest": [Vector2i(1, 1), true, "store", true],
	"bookshelf": [Vector2i(2, 1), true, "", true], "table": [Vector2i(1, 1), true, "", true],
	"table_long": [Vector2i(2, 1), true, "", true], "chair": [Vector2i(1, 1), false, "", true],
	"stool": [Vector2i(1, 1), false, "", true], "bench": [Vector2i(2, 1), false, "", true],
	"weapon_rack": [Vector2i(2, 1), true, "display", true], "armor_stand": [Vector2i(1, 1), true, "display", true],
	"showcase": [Vector2i(1, 1), true, "display", true], "fireplace": [Vector2i(2, 1), true, "light", true],
	"lamp": [Vector2i(1, 1), true, "light", true], "plant": [Vector2i(1, 1), true, "", true],
	"rug": [Vector2i(2, 2), false, "", true], "counter": [Vector2i(2, 1), true, "", false],
	"workbench": [Vector2i(2, 1), true, "", false], "anvil": [Vector2i(1, 1), true, "", false],
	"alchemy_table": [Vector2i(2, 1), true, "", false], "barrel": [Vector2i(1, 1), true, "", true],
	"crate": [Vector2i(1, 1), true, "", true],
}
const SLOTS := {"weapon_rack": ["weapon", "weapon"], "armor_stand": ["helmet", "armor", "shield"], "showcase": ["any"]}
var _art: GDScript
var _atlas: Image

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_furniture: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
	_art = load("res://scripts/world/furniture_art.gd")
	_atlas = (load("res://assets/tiles/furniture.png") as Texture2D).get_image()
	if _atlas.is_compressed():
		_atlas.decompress()
	_check_catalog()
	_check_art()
	_check_items()
	_check_houses()
	_check_npcs()
	if not _shots.is_empty():
		await _draw_rooms()
	print("check_furniture: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(1 if _fails.size() else 0)

func _check_catalog() -> void:
	_check(_art.kinds().size() == CONTRACT.size(), "quantidade de móveis (%d)" % _art.kinds().size())
	_check(_art.styles() == STYLES, "cinco estilos")
	for kind: String in CONTRACT:
		var want: Array = CONTRACT[kind]
		var got: Dictionary = _art.info(kind)
		_check(got.get("size") == want[0] and got.get("solid") == want[1] and got.get("function") == want[2] and got.get("sold") == want[3],
			"%s segue o plano (%s)" % [kind, got])
		_check(_art.size(kind, "e") == Vector2i(want[0].y, want[0].x), "%s troca largura e altura de lado" % kind)
		_check(_art.cells(kind, Vector2i(3, 4), "w").size() == want[0].x * want[0].y, "%s: células ocupadas" % kind)
	_check(_art.info("wardrobe").storage == 20 and _art.info("chest").storage == 12, "espaço do armário e do baú")
	_check(_art.layer("rug") == "floor", "tapete no piso")
	_check(_art.info("nada").is_empty() and _art.texture("nada", "bastiao") == null, "móvel desconhecido não quebra")

func _check_art() -> void:
	var limit := Rect2i(Vector2i.ZERO, _atlas.get_size())
	for kind: String in CONTRACT:
		var looks := {}
		for style: String in STYLES:
			for face: String in FACES:
				var where := "%s/%s/%s" % [kind, style, face]
				var frames: int = _art.info(kind).frames
				var last := PackedByteArray()
				for f in frames:
					var tex: AtlasTexture = _art.texture(kind, style, face, f)
					if tex == null:
						_check(false, where + " sem desenho")
						continue
					var rect := Rect2i(tex.region)
					var img := _atlas.get_region(rect) if limit.encloses(rect) else Image.new()
					_check(not img.is_empty() and img.get_used_rect().get_area() > 200, "%s quadro %d visível" % [where, f])
					var data := img.get_data()
					# De costas ou de lado, o fogo pode ficar escondido.
					if f > 0 and (face == "s" or kind == "chest"):
						_check(data != last, "%s: quadro %d muda" % [where, f])
					last = data
				var area: Rect2 = _art.bounds(kind, style, face)
				var cells := Rect2(Vector2.ZERO, Vector2(_art.size(kind, face) * 32))
				_check(area.intersects(cells) and cells.grow_individual(24, 60, 16, 12).encloses(area), "%s encaixa na célula (%s)" % [where, area])
				if face == "s":
					looks[last.hex_encode().sha256_text()] = true
				var slots: Array = _art.slots(kind, face)
				_check(slots.map(func(s): return s.accepts) == SLOTS.get(kind, []), where + ": âncoras")
				for s: Dictionary in slots:
					_check(area.grow(6).has_point(s.pos) and s.size >= 16, "%s: âncora sobre o móvel (%s)" % [where, s.pos])
				var light: Dictionary = _art.light(kind, style, face)
				_check(light.is_empty() == (_art.info(kind).function != "light"), where + ": luz")
				if not light.is_empty():
					_check(area.has_point(light.pos) and light.radius > 40.0, where + ": luz sobre o móvel")
		_check(looks.size() == STYLES.size(), "%s tem desenho próprio em cada cidade" % kind)

func _check_items() -> void:
	var db := _g("ItemDB")
	var lookup: GDScript = load("res://scripts/globals/sprite_lookup.gd")
	var names := {}
	for kind: String in CONTRACT:
		var last := 0
		for style: String in STYLES:
			var id := "furn_%s_%s" % [kind, style]
			if not CONTRACT[kind][3]:
				_check(not db.has_item(id), id + " não está à venda")
				continue
			if not db.has_item(id):
				_check(false, id + " sem item")
				continue
			var item: Dictionary = db.get_item(id)
			_check(item.type == "furniture" and item.kind == kind and item.style == style and item.stack, id + ": campos")
			_check(not String(item.name).is_empty() and not names.has(item.name), "%s: nome próprio (%s)" % [id, item.name])
			names[item.name] = true
			_check(String(item.description).length() > 20, id + ": descrição")
			_check(int(item.value) > 0 and int(item.value) >= last, "%s: preço cresce por cidade (%d)" % [id, item.value])
			last = int(item.value)
			_check(db.tier(id) == "common" and not db.is_equipable(id), id + ": comum e não equipável")
			_check(db.describe(id, "knight").contains("Mobília"), id + ": tipo na descrição")
			var icon: Texture2D = lookup.for_item(id)
			_check(icon != null and icon.get_size() == Vector2(32, 32) and icon.get_image().get_used_rect().get_area() > 150, id + ": ícone")
	for id: String in db.all_ids():
		if db.get_item(id).get("type") == "furniture":
			_check(CONTRACT.has(db.get_item(id).kind), id + " existe no catálogo")

func _check_houses() -> void:
	var img := (load("res://assets/tiles/houses_large.png") as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	_check(img.get_size() == Vector2i(1536, 2560), "tamanho de houses_large (%s)" % img.get_size())
	var plans := {"inn": [0, Vector2i(14, 10), Vector2i(6, 9)], "home": [448, Vector2i(8, 7), Vector2i(3, 6)], "workshop": [704, Vector2i(7, 5), Vector2i(3, 4)],
		"stable": [960, Vector2i(8, 6), Vector2i(3, 5)], "tavern": [1216, Vector2i(10, 8), Vector2i(4, 7)]}
	for row in 8:
		var n := 0
		for plan: String in plans:
			var origin := Vector2i(plans[plan][0], row * 320)
			var door: Vector2i = plans[plan][2]
			var hole := 0
			for y in range(1, plans[plan][1].y - 1):
				for x in range(1, plans[plan][1].x - 1):
					hole += int(img.get_pixelv(origin + Vector2i(x, y) * 32 + Vector2i(16, 16)).a < 1.0)
			_check(hole == 0, "%s %d: piso completo" % [plan, row])
			# A frente repete a parede no batente e deixa a escada livre.
			var front := Vector2i(928, row * 320 + n * 32)
			var beam := Vector2i(11, 16)
			_check(img.get_pixelv(front + Vector2i(5, 16)).a == 0.0 and img.get_pixelv(front + beam).a == 1.0
				and img.get_pixelv(front + beam) == img.get_pixelv(origin + door * 32 + beam), "%s %d: frente da porta" % [plan, row])
			n += 1

func _check_npcs() -> void:
	var app: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/appearance.json")).npcs
	for style: String in STYLES:
		for id: String in ["inn_keeper_" + style, "inn_trader_" + style, "market_carpintaria_" + style]:
			if not app.has(id):
				_check(false, id + " sem aparência")
				continue
			var sheet: String = app[id].layers[0]
			var tex := load("res://assets/chars/%s.png" % sheet) as Texture2D
			var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/chars/%s.json" % sheet))
			_check(tex != null and meta.layers[0].texture == "res://assets/chars/%s.png" % sheet, id + ": sheet própria")

func _draw_rooms() -> void:
	var home := load("res://assets/tiles/houses_large.png") as Texture2D
	var rows := {"bastiao": 0, "altarrubra": 3, "porto_bruma": 7, "solmorto": 1, "fortefrio": 2}
	var spots := [["rug", 3, 3, "s"], ["bookshelf", 1, 1, "s"], ["fireplace", 3, 1, "s"], ["wardrobe", 5, 1, "s"], ["bed_double", 1, 2, "s"],
		["lamp", 3, 2, "s"], ["chest", 6, 2, "s"], ["armor_stand", 6, 3, "s"], ["showcase", 5, 3, "s"], ["chair", 2, 4, "e"], ["table", 3, 4, "s"],
		["chair", 4, 4, "w"], ["plant", 1, 5, "s"], ["weapon_rack", 5, 5, "s"]]
	var shown := {"weapon_rack": ["iron_sword", "iron_spear"], "armor_stand": ["iron_helmet", "plate_armor", "iron_shield"], "showcase": ["regalia_solmorto"]}
	for style: String in STYLES:
		var canvas := Node2D.new()
		canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		canvas.scale = Vector2.ONE * 2.6
		canvas.position = Vector2(300, 90)
		canvas.draw.connect(func() -> void:
			canvas.draw_texture_rect_region(home, Rect2(0, 0, 256, 224), Rect2(448, rows[style] * 320, 256, 224))
			for s: Array in spots:
				var pos := Vector2(s[1], s[2]) * 32
				_art.draw(canvas, s[0], style, pos, s[3], 1)
				for i in shown.get(s[0], []).size():
					_art.draw_slot(canvas, s[0], pos, s[3], i, shown[s[0]][i]))
		root.add_child(canvas)
		await _wait(4)
		root.get_texture().get_image().save_png(_shots.path_join("sala_godot_%s.png" % style))
		canvas.queue_free()
		await _wait(1)
