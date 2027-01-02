class_name Bed
extends Node2D
## Dormir. `Bed.try_sleep(tree, cell)` vale para qualquer cama; `Bed.place`
## cria o ponto de interação ("Dormir (E)") sobre a cama.

## Inimigo em combate até esta distância (células) impede o sono.
const DANGER := 14
const FADE_TIME := 0.5
const SLEEP_TIME := 1.8
const WAKE_TEXT := "Você acordou descansado: +10% de XP por 24 horas."

## Célula consultada em Housing.bed_refusal.
var cell := Vector2i.ZERO
var interact_range := 56.0
var _label := Label.new()

## Ponto de interação na cama que ocupa `size` células a partir de `bed_cell`
## (canto noroeste). `parent` é o mapa ou um filho dele.
static func place(parent: Node2D, bed_cell: Vector2i, size := Vector2i(1, 2)) -> Bed:
	var bed := Bed.new()
	bed.cell = bed_cell
	parent.add_child(bed)
	bed.global_position = Vector2(bed_cell * Grid.TILE) + Vector2(size * Grid.TILE) / 2.0
	bed.interact_range = 40.0 + 16.0 * maxi(size.x, size.y)
	return bed

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("bed")
	z_index = 3
	InputHints.bind(_label, func() -> void: _label.text = InputHints.adapt(Lang.t("Dormir (E)")))
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-60, -46)
	_label.size = Vector2(120, 16)
	_label.add_theme_font_size_override("font_size", 12)
	_label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.77))
	_label.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02))
	_label.add_theme_constant_override("outline_size", 3)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.hide()
	add_child(_label)

func _process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	_label.visible = player != null and player.global_position.distance_to(global_position) <= interact_range

func get_interact_label() -> String:
	return Lang.t("Dormir")

func interact(_player: Node = null) -> void:
	try_sleep(get_tree(), cell)

## Motivo para não dormir na cama de `bed_cell` agora ("" = pode).
static func refusal(tree: SceneTree, bed_cell: Vector2i) -> String:
	var why := Housing.bed_refusal(bed_cell)
	if not why.is_empty():
		return why
	if not GameClock.can_sleep():
		return Lang.t("Você ainda não está com sono.")
	return Lang.t("Há inimigos por perto. Não dá para dormir agora.") if in_danger(tree) else ""

## Algum inimigo em combate a até DANGER células do jogador?
static func in_danger(tree: SceneTree) -> bool:
	var player := tree.get_first_node_in_group("player") as Node2D
	return tree.get_nodes_in_group("enemy").any(func(e: Node) -> bool:
		return e.get("_engaged") and Grid.cell_distance(Grid.cell_of(e), Grid.cell_of(player)) <= DANGER)

## Dorme. false = recusado (o motivo já foi avisado). `instant` pula o
## escurecimento (testes).
static func try_sleep(tree: SceneTree, bed_cell: Vector2i, instant := false) -> bool:
	var why := refusal(tree, bed_cell)
	if not why.is_empty():
		EventBus.toast_requested.emit(why)
		return false
	if instant:
		_wake(tree)
	else:
		_sleep(tree)
	return true

static func _wake(tree: SceneTree) -> void:
	GameClock.sleep()
	tree.get_first_node_in_group("player").get_node("Stats").restore_full()
	EventBus.toast_requested.emit(Lang.t(WAKE_TEXT))

static func _sleep(tree: SceneTree) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 99
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.08)
	shade.modulate.a = 0.0
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(shade)
	var hour := Label.new()
	hour.set_anchors_preset(Control.PRESET_FULL_RECT)
	hour.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hour.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hour.add_theme_font_size_override("font_size", 64)
	hour.add_theme_color_override("font_color", Color("ffda87"))
	shade.add_child(hour)
	tree.root.add_child(layer)
	UIPause.acquire(layer)
	var from := GameClock.minutes
	var hours := GameClock.sleep_hours()
	var show_hour := func(k: float) -> void:
		var m := int(fposmod(from + k * hours * 60.0, GameClock.DAY))
		hour.text = "%02d:%02d" % [m / 60, m % 60]
	show_hour.call(0.0)
	var tw := layer.create_tween()
	tw.tween_property(shade, "modulate:a", 1.0, FADE_TIME)
	tw.tween_method(show_hour, 0.0, 1.0, SLEEP_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(_wake.bind(tree))
	tw.tween_interval(0.25)
	tw.tween_property(shade, "modulate:a", 0.0, FADE_TIME)
	await tw.finished
	UIPause.release(layer)
	layer.queue_free()
