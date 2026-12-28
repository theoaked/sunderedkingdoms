class_name QuestPoint
extends Node2D
## Ponto de missão no mapa: algo a acender, plantar, examinar, consertar, a
## bandeira de uma defesa ou a pessoa que espera escolta. Não ocupa célula.
## Arte: assets/tiles/quest_props.png (tools/build_quest_props.py).

signal used(index: int)

const SHEET_DATA := "res://assets/tiles/quest_props.json"
const VisualScript := preload("res://scripts/visual/character_visual.gd")
const FONT_COLOR := Color(0.953, 0.902, 0.769)
static var _atlas: Dictionary = {}
static var _sheets: Array = []

var quest_id := ""
var index := -1
var info: Dictionary = {}
var interact_range := 60.0
## Os pontos de luta e escolta ficam escondidos enquanto valem.
var _busy := false
var _done := false
var _settled := false
var _fresh := true
var _spent := false
var _progress := -1.0
var _from := Vector2i.ZERO
var _label := Label.new()
var _light: Node2D
var _t := 0.0

static func art() -> Dictionary:
	if _atlas.is_empty():
		# quest_props.json e as folhas extras (quest_props_<nome>.json).
		_atlas = {"kinds": {}}
		for file in DirAccess.get_files_at(SHEET_DATA.get_base_dir()):
			if not file.begins_with("quest_props") or file.get_extension() != "json":
				continue
			var path := SHEET_DATA.get_base_dir().path_join(file)
			var kinds: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path)).kinds
			for kind: String in kinds:
				if _atlas.kinds.has(kind):
					push_error("%s repete a peça %s" % [file, kind])
					continue
				kinds[kind]["sheet"] = _sheets.size()
				_atlas.kinds[kind] = kinds[kind]
			_sheets.append(load(path.get_basename() + ".png"))
	return _atlas

func setup(id: String, at: int, data: Dictionary) -> void:
	quest_id = id
	index = at
	info = data

func _ready() -> void:
	add_to_group("quest_point")
	add_to_group("interactable")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if info.has("npc"):
		set_meta("appearance_id", String(info.npc))
		var vis := VisualScript.new()
		vis.name = "Visual"
		add_child(vis)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.z_index = 4
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_color_override("font_color", FONT_COLOR)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	# A câmera amplia 2×: metade da escala com a letra no tamanho original.
	_label.scale = Vector2(0.5, 0.5)
	_label.size = Vector2(480, 56)
	_label.position = Vector2(-120, _top() - 32)
	_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_label.hide()
	add_child(_label)
	EventBus.player_damaged.connect(func(_a: int, _s: Node) -> void: _stop(Lang.t("Interrompido.")))
	refresh()

func refresh() -> void:
	if _settled:
		return
	_done = _spent or not quest_id.is_empty() and index >= 0 and index in QuestLog.used_points(quest_id)
	_label.text = "%s\n%s (E / A)" % [info.get("label", ""), info.get("verb", Lang.t("Usar"))]
	_update_light()
	queue_redraw()

## Fica no mundo já pronto (ou como estava, com `on` falso), sem interação.
func settle(on := true) -> void:
	_settled = true
	_done = on
	remove_from_group("interactable")
	set_process(false)
	_update_light()
	queue_redraw()

## Usado agora, pronto para voltar com `rearm` (lutas dos finais).
func spend() -> void:
	_spent = true
	refresh()

func rearm() -> void:
	_spent = false
	refresh()

func hide_prompt(hidden_now: bool) -> void:
	_busy = hidden_now
	queue_redraw()

func can_interact(_player: Node = null) -> bool:
	return visible and not _done and not _busy and not _settled

func get_interact_label() -> String:
	return String(info.get("verb", Lang.t("Usar")))

func interact(player: Node = null) -> void:
	if not can_interact() or _progress >= 0.0:
		return
	if float(info.get("hold", 0.0)) <= 0.0:
		used.emit(index)
		return
	_from = Grid.cell_of(player if player else get_tree().get_first_node_in_group("player"))
	_progress = 0.0

func _stop(why := "") -> void:
	if _progress >= 0.0:
		_progress = -1.0
		queue_redraw()
		if not why.is_empty():
			EventBus.toast_requested.emit(why)

func _process(delta: float) -> void:
	_t += delta
	var player := get_tree().get_first_node_in_group("player") as Node2D
	_label.visible = player != null and can_interact() and player.global_position.distance_to(global_position) <= interact_range
	if _progress >= 0.0:
		if player == null or Grid.cell_of(player) != _from:
			_stop(Lang.t("Fique parado até terminar."))
		else:
			_progress += delta / float(info.hold)
			if _progress >= 1.0:
				_progress = -1.0
				used.emit(index)
	if can_interact():
		queue_redraw()

func _frame() -> Dictionary:
	var kinds: Dictionary = art().kinds
	var kind: Dictionary = kinds.get(info.get("kind", "clue"), kinds.clue)
	return kind.frames[mini(1 if _done else 0, kind.frames.size() - 1)]

func _texture() -> Texture2D:
	var kinds: Dictionary = art().kinds
	return _sheets[int(kinds.get(info.get("kind", "clue"), kinds.clue).sheet)]

func _marker_color() -> Color:
	return Color(1.0, 0.84, 0.3)

func _top() -> float:
	return -34.0 if info.has("npc") else 16.0 - float(_frame().rect[3])

func _update_light() -> void:
	if _light:
		_light.queue_free()
		_light = null
	if info.has("npc"):
		return
	var glow: Dictionary = _frame().get("light", {})
	if not glow.is_empty():
		var c: Array = glow.color
		_light = DayLight.add_light(self, Vector2(0, float(glow.y)), float(glow.radius), Color(c[0], c[1], c[2]))

func _draw() -> void:
	if info.has("npc"):
		draw_set_transform(Vector2(0, 11), 0.0, Vector2(1.0, 0.36))
		draw_circle(Vector2.ZERO, 10.0, Color(0.048, 0.026, 0.09, 0.54))
		draw_set_transform(Vector2.ZERO)
	else:
		var f := _frame()
		var r := Rect2(f.rect[0], f.rect[1], f.rect[2], f.rect[3])
		draw_texture_rect_region(_texture(), Rect2(Vector2(-float(f.anchor[0]), 15.0 - float(f.anchor[1])), r.size), r)
	if can_interact() and _fresh and not _label.visible:
		# Losango dourado: é aqui.
		var y := _top() - 9.0 + sin(_t * 3.0) * 2.0
		var pts := PackedVector2Array([Vector2(0, y - 6), Vector2(4, y), Vector2(0, y + 6), Vector2(-4, y)])
		draw_colored_polygon(pts, _marker_color())
		pts.append(pts[0])
		draw_polyline(pts, Color(0.16, 0.09, 0.03), 1.0)
	if _progress >= 0.0:
		draw_rect(Rect2(-19, 19, 38, 6), Color(0, 0, 0, 0.8))
		draw_rect(Rect2(-18, 20, 36.0 * _progress, 4), Color(1.0, 0.84, 0.3))
