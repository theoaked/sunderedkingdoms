class_name QuestPoint
extends Node2D
## Ponto de missão no mapa: algo a acender, plantar, examinar, consertar, a
## bandeira de uma defesa ou a pessoa que espera escolta.

signal used(index: int)

const SHEET_DATA := "res://assets/tiles/quest_props.json"
const Relics := preload("res://scripts/world/prop_art.gd")
const Depth := preload("res://scripts/world/depth_order.gd")
const LIT := ["campfire", "brazier", "candles", "rune", "oven"]
const VisualScript := preload("res://scripts/visual/character_visual.gd")
const FONT_COLOR := Color(0.953, 0.902, 0.769)
static var _atlas: Dictionary = {}
static var _sheets: Array = []

var quest_id := ""
var index := -1
var info: Dictionary = {}
var interact_range := 60.0
var anchor_cell := Vector2i.ZERO
var approach_cell := Vector2i.ZERO
## Os pontos de luta e escolta ficam escondidos enquanto valem.
var _busy := false
var _done := false
var _settled := false
var _fresh := true
var _spent := false
var _progress := -1.0
var _from := Vector2i.ZERO
var _label := Label.new()
var _prop: Node2D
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
	InputHints.device().changed.connect(func() -> void:
		if not info.is_empty() and not _settled:
			_write_label())
	anchor_cell = Grid.world_to_cell(global_position)
	approach_cell = anchor_cell
	add_to_group("quest_point")
	add_to_group("interactable")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_living():
		y_sort_enabled = true
		_prop = Node2D.new()
		_prop.draw.connect(_draw_prop)
		add_child(_prop)
	if info.has("npc"):
		set_meta("appearance_id", String(info.npc))
		set_meta("outfit_actor", "@" + quest_id)
		var vis := VisualScript.new()
		vis.name = "Visual"
		add_child(vis)
	if _is_mount():
		var animal := MountSprite.new()
		animal.name = "Mount"
		add_child(animal)
		animal.setup(info.mount)
		animal.set_motion(Vector2.LEFT, false)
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

## O objeto ordena pelo pé da célula em que está, como o resto do cenário. Quem
## muda o ponto de lugar chama de novo (ver PropLayout).
func sort_prop() -> void:
	if _prop:
		_prop.position.y = Depth.sort_y(Grid.world_to_cell(global_position)) - global_position.y
		_prop.queue_redraw()

func _write_label() -> void:
	_label.text = "%s\n%s (%s)" % [info.get("label", ""), info.get("verb", Lang.t("Usar")), InputHints.hint("interact")]

func refresh() -> void:
	if _settled:
		return
	_done = _spent or not quest_id.is_empty() and index >= 0 and index in QuestLog.used_points(quest_id)
	if info.get("pickup", false):
		# PropLayout ignora pontos invisíveis. Uma sequência reiniciada os repõe.
		visible = not _done
	_write_label()
	_update_light()
	queue_redraw()

## Animal parado (`mount` no ponto): sai sozinho quando é chamado.
func _is_mount() -> bool:
	return not String(info.get("mount", "")).is_empty()

## Gente e bicho ficam na célula do roteiro; só objeto é rearrumado (PropLayout).
func is_living() -> bool:
	return info.has("npc") or _is_mount()

func release_mount() -> void:
	hide()
	var animal := MountSprite.new()
	get_parent().add_child(animal)
	animal.global_position = global_position
	animal.setup(info.mount)
	animal.run_off(Vector2.DOWN)

func play_pickup() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var key := _relic()
	hide()
	if not player or key.is_empty():
		return
	var visual := player.get_node_or_null("Visual") as CharacterVisual
	if visual:
		visual.play_pickup(global_position - player.global_position)
	GameAudio.play_fx("bag", -7)
	# O sprite é independente do ponto e não tem interação nem colisão.
	var item := Sprite2D.new()
	item.name = "QuestPickup"
	item.texture_filter = texture_filter
	item.z_index = 3
	Relics.sprite(item, key)
	get_parent().add_child(item)
	var start := global_position + item.offset * item.scale
	var initial := item.scale
	item.offset = Vector2.ZERO
	item.global_position = start
	var tween := item.create_tween()
	tween.tween_method(func(t: float) -> void:
		if not is_instance_valid(player):
			return
		var end := player.global_position + Vector2(0, -12)
		var u := smoothstep(0, 1, t)
		item.global_position = start.lerp(end, u) + Vector2.UP * (18 * sin(PI * t))
		item.scale = initial * (1.0 - .85 * u)
		item.modulate.a = 1.0 - smoothstep(.65, 1, t)
	, 0.0, 1.0, .42)
	tween.tween_callback(item.queue_free)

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
	if _label.visible and player.has_method("find_interactable_near"):
		_label.visible = player.find_interactable_near(player.global_position, -1.0) == self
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
	var key := _relic()
	if not key.is_empty():
		return Relics.bounds(key).position.y - 16.0
	if _is_mount():
		return -36.0
	return -34.0 if info.has("npc") else 16.0 - float(_frame().anchor[1])

func _relic() -> String:
	if info.has("npc") or _is_mount():
		return ""
	var key := String(info.get("kind", "clue"))
	if key in LIT:
		return key if _done or self is LorePoint else key + "_off"
	if key == "sol_font_done" or (key == "sol_font" and _done):
		return "fountain"
	if key == "lever" and _done:
		return "lever_on"
	# Para abrir ou reparar, use o par de quadros da mesma folha desde o início.
	# As demais peças de uso conservam a arte ao perder o marcador.
	if info.has("pickup"):
		if not info.pickup and key in ["crate", "wreck", "cage", "grave", "cairn", "banner", "totem"]:
			return ""
	elif _done:
		return ""
	return key if Relics.texture(key) else ""

func _update_light() -> void:
	sort_prop()
	_label.position.y = _top() - 32
	if _light:
		_light.queue_free()
		_light = null
	if info.has("npc"):
		return
	var glow: Dictionary = _frame().get("light", {})
	if self is LorePoint and _relic() in LIT:
		glow = art().kinds[info.kind].frames[1].get("light", {})
	if not glow.is_empty():
		var c: Array = glow.color
		_light = DayLight.add_light(self, Vector2(float(glow.get("x", 0)), float(glow.y)), float(glow.radius), Color(c[0], c[1], c[2]))

func _draw_prop() -> void:
	_prop.draw_set_transform(-_prop.position)
	var key := _relic()
	if not key.is_empty():
		Relics.draw(_prop, Vector2(-16,-16), key)
		return
	var f := _frame()
	var r := Rect2(f.rect[0], f.rect[1], f.rect[2], f.rect[3])
	var anchor := Vector2(f.anchor[0], f.anchor[1])
	_prop.draw_texture_rect_region(_texture(), Rect2(Vector2(0, 16) - anchor, r.size), r)

func _draw() -> void:
	if info.has("npc"):
		draw_set_transform(Vector2(0, 11), 0.0, Vector2(1.0, 0.36))
		draw_circle(Vector2.ZERO, 10.0, Color(0.048, 0.026, 0.09, 0.54))
		draw_set_transform(Vector2.ZERO)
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
