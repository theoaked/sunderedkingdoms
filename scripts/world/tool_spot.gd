extends Node2D
## Um lugar que pede ferramenta (ver tool_spots.gd):
##   post   mourão de travessia: o gancho leva ao mourão do outro lado
##   crack  parede rachada que é um atalho até a outra ponta
##   niche  parede rachada que guarda um esconderijo (baú sem peça de baú)

const Tools := preload("res://scripts/world/tools.gd")
const SHOW_RANGE := 58.0
## A lanterna mostra a rachadura desta distância.
const LANTERN_RANGE := 200.0
const ROPE := Color("c9a56a")
const GLOW := Color(1.0, 0.82, 0.45)

var info: Dictionary = {}
var kind := ""
var at := Vector2i.ZERO
var to := Vector2i.ZERO
var other: Node2D
var interact_range := SHOW_RANGE
var _label := Label.new()
var _t := randf() * 5.0
var _near := false
var _lit := false
## Lado da parede em relação à célula em que se fica.
var _wall := Vector2i.UP

func setup(p_info: Dictionary, p_kind: String, p_at: Vector2i, p_to: Vector2i) -> void:
	info = p_info
	kind = p_kind
	at = p_at
	to = p_to
	var d := to - at
	_wall = Vector2i(signi(d.x), 0) if absi(d.x) > absi(d.y) else Vector2i(0, signi(d.y))

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("tool_spot")
	_label.add_theme_font_size_override("font_size", 22)
	_label.add_theme_constant_override("outline_size", 7)
	_label.add_theme_color_override("font_color", Color("fff0cb"))
	_label.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.08))
	_label.scale = Vector2(0.5, 0.5)
	_label.size.x = 280
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-70, -64)
	_label.z_index = 5
	_label.hide()
	add_child(_label)

func tool_id() -> String:
	return "hook" if kind == "post" else "lantern"

func is_empty() -> bool:
	return kind == "niche" and WorldManager.is_chest_opened(String(info.id))

func get_interact_label() -> String:
	if not Tools.has(tool_id()):
		return Lang.t("Examinar")
	match kind:
		"post": return Lang.t("Lançar o gancho")
		"crack": return Lang.t("Passar pela fenda")
		_: return Lang.t("Abrir a parede")

func _process(delta: float) -> void:
	_t += delta
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var gap := player.global_position.distance_to(global_position) if player else INF
	_near = gap <= SHOW_RANGE and not is_empty()
	_lit = kind != "post" and gap <= LANTERN_RANGE and Tools.has("lantern")
	_label.visible = _near
	if _near:
		_label.text = InputHints.adapt("%s (E / A)" % get_interact_label())
	if gap < 700.0:
		queue_redraw()

func interact(player: Node = null) -> void:
	if is_empty():
		EventBus.toast_requested.emit(Lang.t("O esconderijo está vazio."))
		return
	if not Tools.has(tool_id()):
		EventBus.toast_requested.emit(String(Tools.INFO[tool_id()].missing))
		return
	var who: Node2D = player if player else get_tree().get_first_node_in_group("player")
	match kind:
		"post": who.get_node("ToolKit").swing_across(other)
		"crack": who.get_node("ToolKit").slip_through(other)
		"niche": open_niche(who)

## Quebra a parede e entrega o que há dentro. Retorna os itens.
func open_niche(who: Node2D) -> Array:
	var id := String(info.id)
	if WorldManager.is_chest_opened(id):
		return []
	var items := WorldManager.get_chest_items(id, PlayerClassDB.chest_class(GameState.player_class))
	WorldManager.mark_chest_opened(id)
	var names: Array[String] = []
	for e: Dictionary in items:
		QuestLog._give_item(String(e.item_id), int(e.count))
		EventBus.item_picked_up.emit(String(e.item_id), int(e.count))
		var n := String(ItemDB.get_item(e.item_id).get("name", e.item_id))
		names.append("%d %s" % [e.count, n] if int(e.count) > 1 else n)
	VFX.spawn("dash_dust", global_position + Vector2(_wall) * 24.0, {"dir": -Vector2(_wall)})
	GameAudio.at("chest", global_position)
	EventBus.toast_requested.emit(Lang.t("Atrás da parede: %s") % ", ".join(names))
	EventBus.chest_opened.emit(id, items)
	queue_redraw()
	return items

func _draw() -> void:
	if kind == "post":
		_draw_post()
	else:
		_draw_crack()

func _draw_post() -> void:
	# Na beira da célula, para não ficar em cima de quem chega.
	var o := Vector2(_wall) * 13.0
	draw_set_transform(o + Vector2(0, 12), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 9.0, Color(0, 0, 0, 0.35))
	draw_set_transform(o)
	draw_rect(Rect2(-4, -16, 8, 28), Color("3a2415"))
	draw_rect(Rect2(-3, -15, 5, 26), Color("8a5a30"))
	draw_rect(Rect2(-3, -15, 2, 26), Color("b07c45"))
	draw_rect(Rect2(-6, -18, 12, 4), Color("3a2415"))
	draw_rect(Rect2(-5, -17, 10, 2), Color("b07c45"))
	for i in 3:
		draw_rect(Rect2(-5, -8 + i * 3, 10, 2), ROPE if i % 2 == 0 else ROPE.darkened(0.25))
	if Tools.has("hook"):
		draw_arc(Vector2(0, -24 + sin(_t * 3.0) * 1.5), 4.0, 0.4, PI * 1.6, 10, GLOW, 1.5)

func _draw_crack() -> void:
	var o := Vector2(_wall) * 32.0
	if is_empty():
		draw_rect(Rect2(o + Vector2(-11, -12), Vector2(22, 26)), Color("120b0c"))
		draw_rect(Rect2(o + Vector2(-11, -12), Vector2(22, 26)), Color("4b3a35"), false, 2.0)
		return
	var ink := Color(GLOW, 0.65 + 0.3 * sin(_t * 4.0)) if _lit else Color(0.05, 0.03, 0.04, 0.55)
	if _lit:
		for i in 3:
			draw_circle(o, 18.0 - i * 5.0, Color(GLOW, 0.08))
	var pts: Array[Vector2] = [Vector2(-2, -14), Vector2(3, -8), Vector2(-3, -2), Vector2(2, 4), Vector2(-1, 14)]
	for i in pts.size() - 1:
		draw_line(o + pts[i], o + pts[i + 1], ink, 2.0)
	draw_line(o + pts[1], o + Vector2(10, -11), ink, 1.0)
	draw_line(o + pts[2], o + Vector2(-11, 2), ink, 1.0)
	draw_line(o + pts[3], o + Vector2(9, 9), ink, 1.0)
